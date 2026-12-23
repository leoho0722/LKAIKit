#!/usr/bin/env bash
# test-changelog.sh：changelog.sh 的測試。
# 由 run-tests.sh 載入，不單獨執行。
#
# changelog.sh get <檔案> <版號> 印出一個版號的條目，add <檔案> <版號> <Release Notes 檔> 把條目加在所有舊條目之前。
# 條目是 ## <版號> 那一整行之後，到下一個以「## 」開頭的行或檔案結尾，不含前後的空行。
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。

CHANGELOG_SCRIPT="$RELEASE_DIR/changelog.sh"

# prepare_changelog：寫出有說明與兩個條目的 $TEST_TMP/changelog/CHANGELOG.md（CHANGELOG_FILE）
prepare_changelog() {
  CHANGELOG_FILE="$TEST_TMP/changelog/CHANGELOG.md"
  mkdir -p "$TEST_TMP/changelog"
  cat >"$CHANGELOG_FILE" <<'CHANGELOG'
# 版本紀錄

每一版的變更，新的在上面。

## 0.2.0

- 新增甲

### 修正

- 修正乙

## 0.1.0

第一版。
CHANGELOG
}

# write_notes <內容>：以 printf 的 %b 寫出 Release Notes 檔（NOTES_FILE）
write_notes() {
  NOTES_FILE="$TEST_TMP/notes.md"
  printf '%b' "$1" >"$NOTES_FILE"
}

# assert_changelog_failed_cleanly <說明> <訊息要有的片段>：以 1 結束，stdout 是空的，stderr 有那個片段
assert_changelog_failed_cleanly() {
  assert_exit_code 1 "$1 的退出碼"
  assert_file_empty "$TEST_STDOUT" "$1：失敗時 stdout 要是空的"
  assert_file_contains "$TEST_STDERR" "$2" "$1：訊息要說明原因"
}

# assert_add_changes_nothing <說明> <版號> <訊息要有的片段>：add 失敗，而且檔案與資料夾都沒有改變
assert_add_changes_nothing() {
  cp "$CHANGELOG_FILE" "$TEST_TMP/changelog-before.md"

  run_script "$CHANGELOG_SCRIPT" add "$CHANGELOG_FILE" "$2" "$NOTES_FILE"

  assert_changelog_failed_cleanly "$1" "$3"
  if ! cmp -s "$TEST_TMP/changelog-before.md" "$CHANGELOG_FILE"; then
    fail "$1：檔案被修改了" "實際（cat -v）：$(show_file "$CHANGELOG_FILE")"
  fi
  assert_equals "CHANGELOG.md" "$(ls -A1 "$TEST_TMP/changelog")" "$1：資料夾內不該有其他檔案"
}

# spectra-scenario: kotlin-release-automation / Read an entry of the changelog
# spectra-scenario: kotlin-release-automation / Read an entry of the changelog / changelog entries
test_changelog_get_prints_the_entry_up_to_the_next_version() {
  prepare_changelog

  run_script "$CHANGELOG_SCRIPT" get "$CHANGELOG_FILE" 0.2.0

  assert_exit_code 0
  assert_file_equals "$TEST_STDOUT" '- 新增甲\n\n### 修正\n\n- 修正乙\n'
}

# spectra-scenario: kotlin-release-automation / Read an entry of the changelog / changelog entries
test_changelog_get_prints_the_last_entry_up_to_the_end_of_the_file() {
  prepare_changelog
  printf '\n\n' >>"$CHANGELOG_FILE"

  run_script "$CHANGELOG_SCRIPT" get "$CHANGELOG_FILE" 0.1.0

  assert_exit_code 0
  assert_file_equals "$TEST_STDOUT" '第一版。\n'
}

# spectra-scenario: kotlin-release-automation / Read an entry of the changelog / changelog entries
test_changelog_get_fails_for_the_prefix_of_a_version() {
  prepare_changelog

  run_script "$CHANGELOG_SCRIPT" get "$CHANGELOG_FILE" 0.1

  assert_changelog_failed_cleanly "版號只有前半段" "0.1"
}

# spectra-scenario: kotlin-release-automation / Read an entry of the changelog / changelog entries
test_changelog_get_fails_for_a_version_without_an_entry() {
  prepare_changelog

  run_script "$CHANGELOG_SCRIPT" get "$CHANGELOG_FILE" 0.3.0

  assert_changelog_failed_cleanly "沒有這個版號的條目" "0.3.0"
}

# 條目只有標題、沒有內容時，不能當成「Release Notes 是空的」發佈出去
test_changelog_get_fails_for_a_blank_entry() {
  prepare_changelog
  printf '\n## 0.0.9\n\n \t\n' >>"$CHANGELOG_FILE"

  run_script "$CHANGELOG_SCRIPT" get "$CHANGELOG_FILE" 0.0.9

  assert_changelog_failed_cleanly "條目是空的" "0.0.9"
}

# 同一個版號有兩個條目時，不知道該用哪一個
test_changelog_get_fails_for_two_entries_of_the_same_version() {
  prepare_changelog
  printf '\n## 0.2.0\n\n- 另一份\n' >>"$CHANGELOG_FILE"

  run_script "$CHANGELOG_SCRIPT" get "$CHANGELOG_FILE" 0.2.0

  assert_changelog_failed_cleanly "同一個版號有兩個條目" "0.2.0"
}

# repo 真正的 kotlin/CHANGELOG.md：0.1.0 的 Release Notes 就是這個條目，第一次發佈時直接使用
test_changelog_get_reads_the_first_kotlin_version_of_the_repo() {
  run_script "$CHANGELOG_SCRIPT" get "$REPO_ROOT/kotlin/CHANGELOG.md" 0.1.0

  assert_exit_code 0
  assert_equals "第一版，移植自 Swift 版 \`0.3.1\` 的共同流程與 Anthropic。" "$(head -n 1 "$TEST_STDOUT")" "條目的第一行"
  assert_file_contains "$TEST_STDOUT" "- target：Android（minSdk 31）" "條目要包含到最後一點"
  assert_file_not_contains "$TEST_STDOUT" "## " "條目不含任何版號的標題"
}

# spectra-scenario: kotlin-release-automation / Add an entry to the changelog
test_changelog_add_puts_the_entry_before_every_earlier_version() {
  CHANGELOG_FILE="$TEST_TMP/changelog/CHANGELOG.md"
  mkdir -p "$TEST_TMP/changelog"
  printf '%b' '# 版本紀錄\n\n每一版的變更。\n\n## 0.1.0\n\n第一版。\n' >"$CHANGELOG_FILE"
  write_notes '\n### 修正\n\n- 修正丙\n\n'

  run_script "$CHANGELOG_SCRIPT" add "$CHANGELOG_FILE" 0.1.1 "$NOTES_FILE"

  assert_exit_code 0
  assert_file_empty "$TEST_STDOUT"
  assert_file_equals "$CHANGELOG_FILE" \
    '# 版本紀錄\n\n每一版的變更。\n\n## 0.1.1\n\n### 修正\n\n- 修正丙\n\n## 0.1.0\n\n第一版。\n'
  assert_equals "CHANGELOG.md" "$(ls -A1 "$TEST_TMP/changelog")" "資料夾內不該有其他檔案"
}

# 還沒有任何條目時，加在檔案的最後；檔案與 Release Notes 的結尾都沒有 LF 時也要各自成行
test_changelog_add_appends_the_first_entry() {
  prepare_changelog
  printf '%b' '# 版本紀錄\n\n每一版的變更。' >"$CHANGELOG_FILE"
  write_notes '- 第一版'

  run_script "$CHANGELOG_SCRIPT" add "$CHANGELOG_FILE" 0.1.0 "$NOTES_FILE"

  assert_exit_code 0
  assert_file_equals "$CHANGELOG_FILE" '# 版本紀錄\n\n每一版的變更。\n\n## 0.1.0\n\n- 第一版\n'
}

# add 寫進去的條目，get 要讀得出同一份文字：GitHub Release 與接續發佈用的是 get 的結果
test_changelog_get_returns_the_notes_that_add_wrote() {
  prepare_changelog
  # %b 把 \\\\ 寫成 \\：反斜線與 & 都不能被 sed 或 awk 當成特殊字元
  # shellcheck disable=SC2016  # $HOME 與反引號就是要原樣寫進檔案
  write_notes '### 新功能\n\n- 路徑 `a\\\\n&b`，100%% 與 $HOME\n  - 第二層\n'

  run_script "$CHANGELOG_SCRIPT" add "$CHANGELOG_FILE" 0.2.1 "$NOTES_FILE"
  assert_exit_code 0 "add 的退出碼"
  run_script "$CHANGELOG_SCRIPT" get "$CHANGELOG_FILE" 0.2.1

  assert_exit_code 0 "get 的退出碼"
  if ! cmp -s "$NOTES_FILE" "$TEST_STDOUT"; then
    fail "get 印出的文字和 add 的不同" "預期（cat -v）：$(show_file "$NOTES_FILE")" "實際（cat -v）：$(show_file "$TEST_STDOUT")"
  fi
}

test_changelog_add_fails_when_the_version_has_an_entry() {
  prepare_changelog
  write_notes '- 新的說明\n'

  assert_add_changes_nothing "已經有同版號的條目" 0.1.0 "0.1.0"
}

test_changelog_add_fails_for_blank_notes() {
  prepare_changelog
  write_notes ' \t\n\n'

  assert_add_changes_nothing "Release Notes 是空的" 0.2.1 "空"
}

# 有「## 」開頭的行時，get 會在那裡切斷，讀不出完整的條目
test_changelog_add_fails_for_notes_with_a_version_level_heading() {
  prepare_changelog
  write_notes '- 甲\n\n## 新功能\n\n- 乙\n'

  assert_add_changes_nothing "Release Notes 有「## 」開頭的行" 0.2.1 "## "
}

test_changelog_add_fails_for_a_malformed_version() {
  prepare_changelog
  write_notes '- 甲\n'

  assert_add_changes_nothing "版號不合格式" 0.2 "0.2"
}

test_changelog_rejects_wrong_arguments_and_missing_files() {
  prepare_changelog
  write_notes '- 甲\n'

  run_script "$CHANGELOG_SCRIPT"
  assert_changelog_failed_cleanly "沒有引數" "用法"
  run_script "$CHANGELOG_SCRIPT" get "$CHANGELOG_FILE"
  assert_changelog_failed_cleanly "get 少一個引數" "用法"
  run_script "$CHANGELOG_SCRIPT" add "$CHANGELOG_FILE" 0.2.1
  assert_changelog_failed_cleanly "add 少一個引數" "用法"
  run_script "$CHANGELOG_SCRIPT" get "$TEST_TMP/none.md" 0.1.0
  assert_changelog_failed_cleanly "檔案不存在" "none.md"
  run_script "$CHANGELOG_SCRIPT" add "$CHANGELOG_FILE" 0.2.1 "$TEST_TMP/none.md"
  assert_changelog_failed_cleanly "Release Notes 檔不存在" "none.md"
}
