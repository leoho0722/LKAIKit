#!/usr/bin/env bash
# test-script-style.sh：發版 script、假指令、測試與 workflow 的寫法檢查。
# 由 run-tests.sh 載入，不單獨執行。
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。

# 變數名稱後面緊接著中文或全形標點時，要把變數寫成 ${名稱}。
#
# 原因：macOS 的 bash 3.2 在 UTF-8 語系下，會把緊接在後面的非 ASCII 位元組當成變數名稱的一部分。
# 例如 v=abc 時，"$v，後" 的 abc 會不見，輸出也變成亂碼。寫成 "${v}，後" 才正確。
# GitHub 的 macOS runner 預設就是 UTF-8 語系。語系是 C，或用 bash 4 以上時，看不出這個問題。
# 本機與 CI 的結果可能不同，所以只能檢查寫法。
#
# 掃描的檔案：.github/scripts/release/ 底下所有的 script（*.sh 與 tests/fakes/ 的檔案，不含 prompts/*.md），
# 以及 .github/workflows/*.yml 與 action.yml。之後新增的 workflow 也會被掃到。
#
# 規則：變數名稱後面緊接著一個不是可見 ASCII、空格或 Tab 的 byte，就違規。
# - 以 LC_ALL=C 掃描，一個字元一個 byte。
# - 註解不算，也就是第一個非空白字元是 # 的行。
# - $1、$#、${名稱}、$(…) 都不受影響。
test_scripts_brace_variable_names_before_non_ascii_text() {
  local pattern=$'\\$[A-Za-z_][A-Za-z0-9_]*[^ -~\t]'
  local violations="$TEST_TMP/style-violations.txt"
  local scanned_files="$TEST_TMP/style-scanned-files.txt"
  local file relative
  : >"$violations"
  : >"$scanned_files"

  for file in \
    "$RELEASE_DIR"/*.sh \
    "$RELEASE_DIR"/tests/*.sh \
    "$RELEASE_DIR"/tests/fakes/* \
    "$REPO_ROOT"/.github/workflows/*.yml \
    "$REPO_ROOT/action.yml"; do
    if [ ! -f "$file" ]; then
      continue
    fi
    relative="${file#"$REPO_ROOT"/}"
    printf '%s\n' "$relative" >>"$scanned_files"
    LC_ALL=C grep -nE "$pattern" "$file" |
      LC_ALL=C grep -vE '^[0-9]+:[[:space:]]*#' |
      awk -v name="$relative" '{ print name ":" $0 }' >>"$violations"
  done

  # 掃描的範圍沒有寫錯：幾個一定要在裡面的檔案
  assert_file_contains "$scanned_files" ".github/scripts/release/release.sh" "要掃描 release.sh"
  assert_file_contains "$scanned_files" ".github/scripts/release/tests/fakes/gh" "要掃描 tests/fakes 的檔案"
  assert_file_contains "$scanned_files" ".github/workflows/ci.yml" "要掃描 workflow"
  assert_file_contains "$scanned_files" "action.yml" "要掃描 action.yml"

  if [ -s "$violations" ]; then
    fail "變數名稱後面緊接著中文或全形標點，要寫成 \${名稱}（檔案:行號:內容）" "$(cat "$violations")"
  fi
}

# 版號的格式是 MAJOR.MINOR.PATCH，每一段是沒有前導 0 的非負整數。
# next-version.sh、package-version.sh、make-prompt.sh 與 release-lib.sh 各寫了一份 version_pattern=。
# 四份要完全相同，各 script 對「什麼是合格的版號」的判斷才一致。
# 每個檔案剛好要有一行以 version_pattern= 開頭。不同時，列出各檔的那一行
test_scripts_share_the_same_version_pattern() {
  local report="$TEST_TMP/version-pattern-lines.txt" file line count first_line="" mismatch="no"
  : >"$report"

  for file in next-version.sh package-version.sh make-prompt.sh release-lib.sh; do
    count="$(grep -c '^version_pattern=' "$RELEASE_DIR/$file")"
    line="$(grep '^version_pattern=' "$RELEASE_DIR/$file")"
    printf '%s（%s 行）：%s\n' "$file" "$count" "$line" >>"$report"
    if [ "$count" != "1" ]; then
      mismatch="yes"
    fi
    if [ -z "$first_line" ]; then
      first_line="$line"
    elif [ "$line" != "$first_line" ]; then
      mismatch="yes"
    fi
  done

  if [ "$mismatch" = "yes" ]; then
    fail "四個 script 的 version_pattern= 要各剛好一行，而且完全相同" "$(cat "$report")"
  fi
}
