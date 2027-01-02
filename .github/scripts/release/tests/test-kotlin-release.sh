#!/usr/bin/env bash
# test-kotlin-release.sh：kotlin-release.sh 的測試（kotlin-release-automation spec）。
# 由 run-tests.sh 載入，不單獨執行。
#
# 以假的 lkai、gh、gradlew、curl 與暫存的 git repo 測試（bare repo 作為 origin），不連網、不送 AI 請求、不建置 Kotlin 版。
#
# prepare 的報告（write_report）向 stdout 印出下列各行，每行「名稱：值」，不知道的行不印：
#   模式、供應商、模型、fallback 的三行、計畫、升級等級、上一版、新版號、計畫的 commit、備註、失敗的步驟
# 供應商與模型只在需要問 AI 時（升版）才印。以 0 結束時，報告之後接「Release Notes：」與 Release Notes 全文。
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。

KOTLIN_RELEASE_SCRIPT="$RELEASE_DIR/kotlin-release.sh"
KOTLIN_WORKFLOW="$REPO_ROOT/.github/workflows/kotlin-release.yml"

# ---------------------------------------------------------------------------
# 工具
# ---------------------------------------------------------------------------

# run_prepare：在暫存 repo 的根目錄執行 kotlin-release.sh prepare，結果同 run_cmd
run_prepare() {
  run_script "$KOTLIN_RELEASE_SCRIPT" prepare
}

# set_kotlin_version <版號>：把工作目錄的 kotlin/gradle.properties 改成這個版號，不 commit
set_kotlin_version() {
  "$BASH" "$RELEASE_DIR/package-version.sh" set "$TEST_REPO/kotlin/gradle.properties" "$1" ||
    fail "無法把 Kotlin 版的版號改成 $1"
}

# new_kotlin_repo <版號> [<CHANGELOG 有條目的版號>...]：use_fakes、make_test_repo，再加一個 commit 放 Kotlin 版的檔案：
# 真正的 kotlin/gradle.properties（版號固定成 <版號>）、kotlin/lkaikit/build.gradle.kts、kotlin/CHANGELOG.md 與
# 轉給假 gradlew 的 kotlin/gradlew。
# 沒有指定 CHANGELOG 的版號時，只有 <版號> 的條目。條目的內容是「<版號> 的說明」
new_kotlin_repo() {
  local version="$1" entry
  shift
  use_fakes
  make_test_repo
  mkdir -p "$TEST_REPO/kotlin/lkaikit"
  cp "$REPO_ROOT/kotlin/gradle.properties" "$TEST_REPO/kotlin/gradle.properties" || fail "找不到真正的 kotlin/gradle.properties"
  set_kotlin_version "$version"
  printf '// 測試用的 build script\n' >"$TEST_REPO/kotlin/lkaikit/build.gradle.kts"
  printf '#!/usr/bin/env bash\nexec gradlew "$@"\n' >"$TEST_REPO/kotlin/gradlew"
  chmod +x "$TEST_REPO/kotlin/gradlew" || fail "無法設定 kotlin/gradlew 的權限"
  if [ $# -eq 0 ]; then
    set -- "$version"
  fi
  {
    printf '# 版本紀錄\n\n每一版的變更，新的在上面。\n'
    for entry in "$@"; do
      printf '\n## %s\n\n%s 的說明\n' "$entry" "$entry"
    done
  } >"$TEST_REPO/kotlin/CHANGELOG.md"
  repo_git add -- kotlin || fail "git add 失敗"
  repo_git commit -q -m "feat(kotlin): 建立測試用的 Kotlin 版" || fail "git commit 失敗"
}

# finish_kotlin_fixture：把 main 推上 origin，記下狀態
finish_kotlin_fixture() {
  push_main
  snapshot_repo_state
}

# change_kotlin_source [<訊息>]：一個改到會發 Kotlin 版的檔案的 commit
change_kotlin_source() {
  commit_change "${1:-feat(kotlin): 新增公開介面}" "kotlin/lkaikit/src/commonMain/kotlin/Feature.kt"
}

# fixture_kotlin_version_bump：版號 0.1.0，tag kmp-0.1.0（有 Release）之後有一個改 commonMain 的 commit
fixture_kotlin_version_bump() {
  new_kotlin_repo 0.1.0
  make_version_tag kmp-0.1.0
  change_kotlin_source
  finish_kotlin_fixture
}

# assert_prepared <計畫> <版號>：prepare 以 0 結束，報告寫出計畫與版號，而且什麼都沒有改變
assert_prepared() {
  assert_exit_code 0 "prepare 的退出碼"
  assert_has_line "$TEST_STDOUT" "計畫：$1"
  assert_has_line "$TEST_STDOUT" "新版號：$2"
  assert_equals "0" "$(grep -c '^失敗的步驟：' "$TEST_STDOUT")" "成功時沒有「失敗的步驟：」"
  assert_repo_untouched
  assert_no_release_created
}

# assert_nothing_to_prepare：prepare 以 0 結束，沒有可發佈的變更，沒有 AI 請求，什麼都沒有改變
assert_nothing_to_prepare() {
  assert_exit_code 0 "prepare 的退出碼"
  assert_has_line "$TEST_STDOUT" "計畫：nothing-to-release"
  assert_has_line "$TEST_STDOUT" "沒有可發佈的變更。"
  assert_equals "0" "$(grep -c '^新版號：' "$TEST_STDOUT")" "沒有可發佈的變更時不該有「新版號：」"
  assert_no_lkai_request
  assert_repo_untouched
  assert_no_release_created
}

# assert_prepare_failed <失敗的步驟> <訊息要有的片段>：prepare 以 1 結束，報告寫出失敗的步驟，什麼都沒有改變，
# GITHUB_OUTPUT（有設定時）沒有任何輸出，publish 才不會執行
assert_prepare_failed() {
  assert_exit_code 1 "prepare 的退出碼"
  assert_has_line "$TEST_STDOUT" "失敗的步驟：$1" "報告要寫出失敗的步驟"
  assert_file_contains "$TEST_STDERR" "$2" "訊息要說明原因"
  assert_repo_untouched
  assert_no_release_created
  if [ -n "${OUTPUT_FILE:-}" ]; then
    assert_file_empty "$OUTPUT_FILE" "失敗時不寫任何輸出"
  fi
}

# ---------------------------------------------------------------------------
# Kotlin release-relevant files
# ---------------------------------------------------------------------------

# prepare_after_changing <路徑>：tag kmp-0.1.0（有 Release）之後唯一的 commit 改動這個檔案，再執行 prepare
prepare_after_changing() {
  new_kotlin_repo 0.1.0
  make_version_tag kmp-0.1.0
  commit_change "chore: 修改 $1" "$1"
  finish_kotlin_fixture
  run_prepare
}

# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag
# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag / changed file and Kotlin plan
test_kotlin_files_a_common_main_change_is_a_version_bump() {
  prepare_after_changing kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt
  assert_prepared version-bump 0.1.1
}

# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag / changed file and Kotlin plan
test_kotlin_files_an_ios_main_change_is_a_version_bump() {
  prepare_after_changing kotlin/lkaikit/src/iosMain/kotlin/Added.kt
  assert_prepared version-bump 0.1.1
}

# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag / changed file and Kotlin plan
test_kotlin_files_a_build_script_change_is_a_version_bump() {
  prepare_after_changing kotlin/lkaikit/build.gradle.kts
  assert_prepared version-bump 0.1.1
}

# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag / changed file and Kotlin plan
test_kotlin_files_a_version_catalog_change_is_a_version_bump() {
  prepare_after_changing kotlin/gradle/libs.versions.toml
  assert_prepared version-bump 0.1.1
}

# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag / changed file and Kotlin plan
test_kotlin_files_a_test_change_has_nothing_to_release() {
  prepare_after_changing kotlin/lkaikit/src/commonTest/kotlin/AddedTest.kt
  assert_nothing_to_prepare
}

# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag / changed file and Kotlin plan
test_kotlin_files_a_readme_change_has_nothing_to_release() {
  prepare_after_changing kotlin/README.md
  assert_nothing_to_prepare
}

# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag / changed file and Kotlin plan
test_kotlin_files_a_changelog_change_has_nothing_to_release() {
  prepare_after_changing kotlin/CHANGELOG.md
  assert_nothing_to_prepare
}

# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag / changed file and Kotlin plan
test_kotlin_files_a_gradle_wrapper_change_has_nothing_to_release() {
  prepare_after_changing kotlin/gradle/wrapper/gradle-wrapper.properties
  assert_nothing_to_prepare
}

# spectra-scenario: kotlin-release-automation / Classify the file changed after the Kotlin tag / changed file and Kotlin plan
test_kotlin_files_a_swift_change_has_nothing_to_release() {
  prepare_after_changing Sources/LKAICore/LKAIKitInfo.swift
  assert_nothing_to_prepare
}

# repo 的 kotlin/lkaikit/src/ 中每一個 *Main 資料夾，都有一條 <資料夾>/** 的 pattern：新增 source set 時不會漏掉
# spectra-scenario: kotlin-release-automation / A new main source set is covered
test_kotlin_files_every_main_source_set_is_covered() {
  local directory name count=0
  read_script_release_patterns "$KOTLIN_RELEASE_SCRIPT" "$TEST_TMP/script-patterns.txt"

  for directory in "$REPO_ROOT"/kotlin/lkaikit/src/*Main; do
    [ -d "$directory" ] || continue
    name="$(basename "$directory")"
    assert_has_line "$TEST_TMP/script-patterns.txt" "kotlin/lkaikit/src/$name/**" "$name 要在 kotlin-release.sh 的清單中"
    count=$((count + 1))
  done
  if [ "$count" -eq 0 ]; then
    fail "找不到任何 *Main 資料夾：$REPO_ROOT/kotlin/lkaikit/src"
  fi
}

# kotlin-release.yml 的 paths 決定要不要執行，kotlin-release.sh 的清單決定要不要發版，兩份要相同，順序也相同
# spectra-scenario: kotlin-release-automation / The Kotlin workflow and script list the same patterns
test_kotlin_files_workflow_and_script_list_the_same_patterns() {
  read_workflow_release_patterns "$KOTLIN_WORKFLOW" "$TEST_TMP/workflow-patterns.txt" "$REPO_ROOT"
  read_script_release_patterns "$KOTLIN_RELEASE_SCRIPT" "$TEST_TMP/script-patterns.txt"

  assert_files_equal "$TEST_TMP/workflow-patterns.txt" "$TEST_TMP/script-patterns.txt" \
    "kotlin-release.yml 的 paths 與 kotlin-release.sh 的 release_relevant_patterns 不同，兩處要一起改"
}

# 清單中的每一條在 repo 裡都存在：檔案改名或搬走時，清單要跟著改，不然那些變更就不會發版
test_kotlin_files_every_pattern_names_an_existing_path() {
  local pattern
  read_script_release_patterns "$KOTLIN_RELEASE_SCRIPT" "$TEST_TMP/script-patterns.txt"

  while IFS= read -r pattern; do
    case "$pattern" in
      *'/**') [ -d "$REPO_ROOT/${pattern%'/**'}" ] || fail "清單中的資料夾不存在：$pattern" ;;
      *) [ -f "$REPO_ROOT/$pattern" ] || fail "清單中的檔案不存在：$pattern" ;;
    esac
  done <"$TEST_TMP/script-patterns.txt"
}

# prompt 的 <diff> 用的清單（make-prompt.sh 的 use_kotlin_product）和 kotlin-release.sh 的清單相同，順序也相同
test_kotlin_files_the_prompt_diff_uses_the_same_patterns() {
  read_script_release_patterns "$KOTLIN_RELEASE_SCRIPT" "$TEST_TMP/script-patterns.txt"
  sed -n "s/^    ':(glob)\(kotlin\/.*\)'\$/\1/p" "$RELEASE_DIR/make-prompt.sh" >"$TEST_TMP/prompt-patterns.txt"

  assert_files_equal "$TEST_TMP/script-patterns.txt" "$TEST_TMP/prompt-patterns.txt" \
    "make-prompt.sh 的 Kotlin 版 diff_pathspec 要和 kotlin-release.sh 的 release_relevant_patterns 相同"
}

# ---------------------------------------------------------------------------
# Kotlin release plan
# ---------------------------------------------------------------------------

# 只有 Swift 版的 tag 0.3.1：它比 0.1.0 大，但不是 Kotlin 版的版本 tag，不影響計畫
# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan
# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan / Kotlin plans
test_kotlin_plan_with_only_swift_tags_releases_as_is() {
  new_kotlin_repo 0.1.0
  make_version_tag 0.3.1
  finish_kotlin_fixture

  run_prepare

  assert_prepared release-as-is 0.1.0
  assert_has_line "$TEST_STDOUT" "上一版：（無）"
  assert_no_lkai_request
}

# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan / Kotlin plans
test_kotlin_plan_with_a_tag_without_a_release_resumes() {
  new_kotlin_repo 0.1.0
  make_version_tag kmp-0.1.0 no-release
  finish_kotlin_fixture

  run_prepare

  assert_prepared resume 0.1.0
  assert_no_lkai_request
  assert_equals "0" "$(grep -c '^備註：' "$TEST_STDOUT")" "tag 之後沒有變更時沒有備註"
}

# 另外對應 kotlin-library：main 的 VERSION_NAME 是 0.1.1、tag kmp-0.1.1 沒有 Release 時，接續那個 tag，不建立別的 tag 或版本
# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan / Kotlin plans
# spectra-scenario: kotlin-release-automation / Changes remain after a resumed version
# spectra-scenario: kotlin-library / A Kotlin tag whose publication is not complete
test_kotlin_plan_resumes_even_when_changes_follow_the_tag() {
  new_kotlin_repo 0.1.0
  make_version_tag kmp-0.1.0
  set_kotlin_version 0.1.1
  repo_git commit -q -a -m "chore(kotlin): 版本號更新為 0.1.1" || fail "git commit 失敗"
  "$BASH" "$RELEASE_DIR/changelog.sh" get "$TEST_REPO/kotlin/CHANGELOG.md" 0.1.0 >"$TEST_TMP/notes.md" || fail "讀不到條目"
  "$BASH" "$RELEASE_DIR/changelog.sh" add "$TEST_REPO/kotlin/CHANGELOG.md" 0.1.1 "$TEST_TMP/notes.md" || fail "無法加入條目"
  repo_git commit -q -a -m "docs(kotlin): 0.1.1 的條目" || fail "git commit 失敗"
  make_version_tag kmp-0.1.1 no-release
  change_kotlin_source
  finish_kotlin_fixture
  use_github_output

  run_prepare

  assert_prepared resume 0.1.1
  assert_has_line "$TEST_STDOUT" "上一版：0.1.0"
  assert_has_line "$TEST_STDOUT" "備註：kmp-0.1.1 之後的變更不在這次發佈中，這次發佈完成之後會自動開始下一次執行"
  assert_no_lkai_request
  assert_output plan resume
  assert_output version 0.1.1
}

# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan / Kotlin plans
test_kotlin_plan_without_changes_after_the_release_has_nothing_to_release() {
  new_kotlin_repo 0.1.0
  make_version_tag kmp-0.1.0
  finish_kotlin_fixture

  run_prepare

  assert_nothing_to_prepare
}

# prepare_bump_with_the_answer <AI 回答的等級>：升版的情境，再執行 prepare
prepare_bump_with_the_answer() {
  fixture_kotlin_version_bump
  export FAKE_LKAI_BUMP_REPLY="$1"
  run_prepare
}

# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan / Kotlin plans
test_kotlin_plan_a_patch_answer_bumps_the_patch() {
  prepare_bump_with_the_answer patch
  assert_prepared version-bump 0.1.1
  assert_has_line "$TEST_STDOUT" "升級等級：patch"
  assert_has_line "$TEST_STDOUT" "上一版：0.1.0"
}

# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan / Kotlin plans
test_kotlin_plan_a_minor_answer_bumps_the_patch_before_1_0() {
  prepare_bump_with_the_answer minor
  assert_prepared version-bump 0.1.1
}

# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan / Kotlin plans
test_kotlin_plan_a_major_answer_bumps_the_minor_before_1_0() {
  prepare_bump_with_the_answer major
  assert_prepared version-bump 0.2.0
}

# 在 PR 自己把版號改成 0.2.0：照原樣發佈，不問 AI
# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan / Kotlin plans
test_kotlin_plan_a_version_chosen_by_hand_is_released_as_is() {
  new_kotlin_repo 0.1.0 0.2.0 0.1.0
  make_version_tag kmp-0.1.0
  set_kotlin_version 0.2.0
  repo_git commit -q -a -m "chore(kotlin): 版本號改成 0.2.0" || fail "git commit 失敗"
  finish_kotlin_fixture

  run_prepare

  assert_prepared release-as-is 0.2.0
  assert_has_line "$TEST_STDOUT" "上一版：0.1.0"
  assert_equals "0" "$(grep -c '^備註：' "$TEST_STDOUT")" "上一版已經發佈完成，沒有備註"
  assert_no_lkai_request
}

# spectra-scenario: kotlin-release-automation / A version chosen by hand passes over an unfinished one
test_kotlin_plan_a_version_chosen_by_hand_reports_an_unfinished_one() {
  new_kotlin_repo 0.1.1 0.2.0 0.1.1
  make_version_tag kmp-0.1.1 no-release
  set_kotlin_version 0.2.0
  repo_git commit -q -a -m "chore(kotlin): 版本號改成 0.2.0" || fail "git commit 失敗"
  finish_kotlin_fixture

  run_prepare

  assert_prepared release-as-is 0.2.0
  assert_has_line "$TEST_STDOUT" "上一版：0.1.1"
  assert_has_line "$TEST_STDOUT" "備註：kmp-0.1.1 沒有 Release，那一版可能沒有發佈完成，之後的執行不會再接續它（處理方式見 kotlin/README.md）"
}

# 查詢上一版的 Release 失敗時，報告的失敗步驟和訊息說的是同一件事
test_kotlin_plan_fails_when_the_previous_release_cannot_be_checked() {
  new_kotlin_repo 0.1.0 0.2.0 0.1.0
  make_version_tag kmp-0.1.0
  set_kotlin_version 0.2.0
  repo_git commit -q -a -m "chore(kotlin): 版本號改成 0.2.0" || fail "git commit 失敗"
  finish_kotlin_fixture
  export FAKE_GH_LIST_EXIT=1

  run_prepare

  assert_prepare_failed "檢查 Release" "無法列出最近的 Release"
}

# spectra-scenario: kotlin-release-automation / Choose the Kotlin plan / Kotlin plans
test_kotlin_plan_a_greater_kotlin_tag_fails() {
  new_kotlin_repo 0.1.0
  make_version_tag kmp-0.1.0
  make_version_tag kmp-0.2.0
  change_kotlin_source
  finish_kotlin_fixture
  use_github_output

  run_prepare

  assert_prepare_failed "讀取版號" "kmp-0.2.0"
  assert_no_lkai_request
}

# 版號讀 HEAD 的內容：工作目錄中還沒有 commit 的修改不算
test_kotlin_plan_reads_the_version_at_head() {
  new_kotlin_repo 0.1.0
  push_main
  set_kotlin_version 0.9.0

  run_prepare

  assert_exit_code 0 "prepare 的退出碼"
  assert_has_line "$TEST_STDOUT" "新版號：0.1.0"
}

test_kotlin_plan_fails_when_the_version_is_not_declared_once() {
  new_kotlin_repo 0.1.0
  commit_change "VERSION_NAME=0.1.0" kotlin/gradle.properties
  finish_kotlin_fixture

  run_prepare

  assert_prepare_failed "讀取版號" "kotlin/gradle.properties"
}

# tag 不在 HEAD 的歷史中時不接續：那個 commit 不是 main 發佈的內容
test_kotlin_plan_fails_when_the_resumed_tag_is_not_an_ancestor() {
  new_kotlin_repo 0.1.0
  repo_git checkout -q -b side || fail "無法建立分支"
  change_kotlin_source "feat(kotlin): 只在分支上"
  make_version_tag kmp-0.1.0 no-release
  repo_git checkout -q main || fail "無法切回 main"
  finish_kotlin_fixture

  run_prepare

  assert_prepare_failed "檢查 Release" "kmp-0.1.0"
}

test_kotlin_plan_fails_when_the_releases_cannot_be_listed() {
  new_kotlin_repo 0.1.0
  make_version_tag kmp-0.1.0
  finish_kotlin_fixture
  export FAKE_GH_LIST_EXIT=1

  run_prepare

  assert_prepare_failed "檢查 Release" "無法列出最近的 Release"
}

# ---------------------------------------------------------------------------
# Kotlin release notes and changelog
# ---------------------------------------------------------------------------

# 用真正的 kotlin/CHANGELOG.md：第一次執行發佈的就是 0.1.0，Release Notes 是已經寫好的條目
# spectra-scenario: kotlin-release-automation / Publish the first Kotlin version without an AI request
test_kotlin_notes_the_first_version_uses_the_changelog_entry() {
  new_kotlin_repo 0.1.0
  cp "$REPO_ROOT/kotlin/CHANGELOG.md" "$TEST_REPO/kotlin/CHANGELOG.md"
  repo_git commit -q -a -m "docs(kotlin): 真正的 CHANGELOG" || fail "git commit 失敗"
  finish_kotlin_fixture
  use_github_output
  release_mode
  "$BASH" "$RELEASE_DIR/changelog.sh" get "$REPO_ROOT/kotlin/CHANGELOG.md" 0.1.0 >"$TEST_TMP/entry.md" || fail "讀不到 0.1.0 的條目"

  run_prepare

  assert_prepared release-as-is 0.1.0
  assert_output publish true
  assert_output plan release-as-is
  assert_output version 0.1.0
  assert_output notes "$(cat "$TEST_TMP/entry.md")"
  assert_file_not_contains "$FAKE_LOG_DIR/calls.log" "lkai" "完全沒有呼叫 lkai"
  assert_equals "0" "$(grep -c -E '^(供應商|模型)：' "$TEST_STDOUT")" "沒有問 AI 時，報告不寫供應商與模型"
}

# spectra-scenario: kotlin-release-automation / A version chosen by hand has no changelog entry
test_kotlin_notes_a_version_without_an_entry_fails() {
  new_kotlin_repo 0.2.0 0.1.0
  finish_kotlin_fixture
  use_github_output

  run_prepare

  assert_prepare_failed "讀取 CHANGELOG" "kotlin/CHANGELOG.md 沒有 0.2.0 的條目"
}

# 接續發佈讀的是 tag 那個 commit 的條目：之後在 main 上改過的文字不算
test_kotlin_notes_a_resume_reads_the_entry_at_the_tag() {
  new_kotlin_repo 0.1.0
  make_version_tag kmp-0.1.0 no-release
  commit_change "- tag 之後才加上的一行" kotlin/CHANGELOG.md
  finish_kotlin_fixture
  use_github_output

  run_prepare

  assert_prepared resume 0.1.0
  assert_output notes "0.1.0 的說明"
}

# spectra-scenario: kotlin-release-automation / The AI release notes contain a version heading
test_kotlin_notes_with_a_version_level_heading_are_rejected() {
  fixture_kotlin_version_bump
  use_github_output
  release_mode
  export FAKE_LKAI_NOTES=$'### 修正\n\n- 甲\n\n## 新功能\n\n- 乙\n'

  run_prepare

  assert_prepare_failed "撰寫 Release Notes" "這次不發佈任何東西"
  assert_wrapped_in_stop_commands "$TEST_STDERR" "## 新功能"
}

test_kotlin_notes_that_are_blank_are_rejected() {
  fixture_kotlin_version_bump
  use_github_output
  export FAKE_LKAI_NOTES=$' \n\n'

  run_prepare

  assert_prepare_failed "撰寫 Release Notes" "Release Notes 是空的"
}

# ---------------------------------------------------------------------------
# Kotlin bump level and release notes prompts
# ---------------------------------------------------------------------------

# spectra-scenario: kotlin-release-automation / The provider fails and the fallback answers a Kotlin request
test_kotlin_requests_use_the_fallback_when_the_provider_fails() {
  fixture_kotlin_version_bump
  set_fallback_variables openai gpt-6-luna
  export FAKE_LKAI_FAIL_PROVIDER=anthropic

  run_prepare

  assert_prepared version-bump 0.1.1
  assert_retried_with_the_fallback bump-level
  assert_retried_with_the_fallback release-notes
  assert_has_line "$TEST_STDOUT" "改用 fallback 的請求：判斷升級等級、撰寫 Release Notes"
}

# 兩個請求用的都是 Kotlin 版的範本，範圍從 kmp-0.1.0 開始；Release Notes 的 prompt 帶著算出來的新版號
test_kotlin_requests_send_the_kotlin_prompts() {
  fixture_kotlin_version_bump

  run_prepare

  assert_prepared version-bump 0.1.1
  local kind prompt
  for kind in bump-level release-notes; do
    prompt="$FAKE_LOG_DIR/lkai-$kind-1.prompt"
    assert_file_contains "$prompt" "io.github.leoho0722:lkaikit" "${kind}：要用 Kotlin 版的範本"
    assert_has_line "$prompt" "上一版：0.1.0"
    assert_has_line "$prompt" "feat(kotlin): 新增公開介面"
  done
  assert_has_line "$FAKE_LOG_DIR/lkai-release-notes-1.prompt" "要發佈的版號：0.1.1"
}

test_kotlin_requests_reject_an_unknown_bump_level() {
  fixture_kotlin_version_bump
  use_github_output
  export FAKE_LKAI_BUMP_REPLY="應該是 minor"

  run_prepare

  assert_prepare_failed "判斷升級等級" "不是 major、minor 或 patch"
}

# ---------------------------------------------------------------------------
# Kotlin release preparation writes nothing
# ---------------------------------------------------------------------------

# spectra-scenario: kotlin-release-automation / Prepare a version bump
test_kotlin_prepare_a_version_bump_writes_the_outputs_and_the_summary() {
  fixture_kotlin_version_bump
  use_github_output
  use_step_summary
  release_mode
  export FAKE_LKAI_BUMP_REPLY=patch
  export FAKE_LKAI_NOTES=$'### 新功能\n\n- 測試用的項目\n'

  run_prepare

  assert_prepared version-bump 0.1.1
  assert_output publish true
  assert_output plan version-bump
  assert_output version 0.1.1
  assert_output commit "$(repo_git rev-parse HEAD)"
  assert_output notes $'### 新功能\n\n- 測試用的項目'
  assert_has_line "$TEST_STDOUT" "模式：release"
  assert_has_line "$TEST_STDOUT" "供應商：anthropic"
  assert_has_line "$TEST_STDOUT" "計畫的 commit：$(repo_git rev-parse HEAD)"
  assert_wrapped_in_stop_commands "$TEST_STDOUT" "- 測試用的項目"
  assert_has_line "$SUMMARY_FILE" "- 計畫：version-bump"
  assert_has_line "$SUMMARY_FILE" "- 升級等級：patch"
  assert_has_line "$SUMMARY_FILE" "- 上一版：0.1.0"
  assert_has_line "$SUMMARY_FILE" "- 新版號：0.1.1"
  assert_has_line "$SUMMARY_FILE" "- 測試用的項目"
  assert_has_line "$SUMMARY_FILE" "已有的內容" "附加時不能蓋掉已有的內容"
}

# AI 的 Release Notes 裡有像是輸出的行，也有常見的分隔字串：不能多出或改掉任何輸出
# spectra-scenario: kotlin-release-automation / Release notes try to define an output
test_kotlin_prepare_release_notes_cannot_define_an_output() {
  fixture_kotlin_version_bump
  use_github_output
  release_mode
  export FAKE_LKAI_NOTES=$'- 甲\npublish=false\nEOF\nversion=9.9.9\nplan<<EOF\nresume\nEOF\n- 乙\n'

  run_prepare

  assert_prepared version-bump 0.1.1
  assert_output publish true
  assert_output plan version-bump
  assert_output version 0.1.1
  assert_output notes $'- 甲\npublish=false\nEOF\nversion=9.9.9\nplan<<EOF\nresume\nEOF\n- 乙'
}

# 沒有設定模式時是 dry run：印出一樣的報告，但 publish 是 false，publish job 不會執行
test_kotlin_prepare_a_dry_run_never_asks_for_a_publication() {
  fixture_kotlin_version_bump
  use_github_output

  run_prepare

  assert_prepared version-bump 0.1.1
  assert_has_line "$TEST_STDOUT" "模式：dry-run"
  assert_has_line "$TEST_STDOUT" "測試用的 Release Notes" "報告要有 Release Notes 全文"
  assert_output publish false
  assert_output plan version-bump
}

test_kotlin_prepare_nothing_to_release_does_not_publish() {
  new_kotlin_repo 0.1.0
  make_version_tag kmp-0.1.0
  finish_kotlin_fixture
  use_github_output
  release_mode

  run_prepare

  assert_nothing_to_prepare
  assert_output publish false
  assert_output plan nothing-to-release
}

test_kotlin_prepare_fails_when_the_outputs_cannot_be_written() {
  fixture_kotlin_version_bump
  release_mode
  export GITHUB_OUTPUT="$TEST_TMP/no-such-directory/output.txt"

  run_prepare

  assert_prepare_failed "寫入輸出" "GITHUB_OUTPUT"
}

test_kotlin_prepare_rejects_the_release_mode_outside_github_actions() {
  fixture_kotlin_version_bump
  export LKAI_RELEASE_DRY_RUN=false

  run_prepare

  assert_exit_code 1 "prepare 的退出碼"
  assert_file_contains "$TEST_STDERR" "只能在 GitHub Actions 中執行"
  assert_file_empty "$TEST_STDOUT" "模式還沒選定時沒有報告"
  assert_no_lkai_request
}

# ---------------------------------------------------------------------------
# Anthropic 的 access token（規則與 Swift 版共用，完整的情境見 test-release.sh）
# ---------------------------------------------------------------------------

# spectra-scenario: kotlin-release-automation / The Kotlin preparation exchanges a token for each attempt
test_kotlin_prepare_exchanges_a_token_before_each_lkai_attempt() {
  fixture_kotlin_version_bump
  use_step_summary
  use_github_output
  release_mode

  run_prepare

  assert_prepared version-bump 0.1.1
  assert_exchange_count 2
  assert_equals $'anthropic sk-ant-oat01-test-access-token-1\nanthropic sk-ant-oat01-test-access-token-2' \
    "$(cat "$FAKE_CREDENTIALS_DIR/lkai-access-tokens.txt")" "每次 lkai 收到自己那一次換來的 access token"
  assert_no_token_leaked
  assert_equals "lkai LKAI_ANTHROPIC_ACCESS_TOKEN" "$(sort -u "$FAKE_CREDENTIALS_DIR/visible.log")" \
    "只有 lkai 看得到 access token，沒有指令看得到請求用的 token"
}

# spectra-scenario: kotlin-release-automation / The Kotlin preparation cannot exchange a token
test_kotlin_prepare_fails_when_the_exchange_is_rejected() {
  fixture_kotlin_version_bump
  use_github_output
  release_mode
  export FAKE_TOKEN_STATUS=401

  run_prepare

  assert_prepare_failed "判斷升級等級" "authentication history"
  assert_no_lkai_request
}

# ---------------------------------------------------------------------------
# publish：情境與工具
# ---------------------------------------------------------------------------

# 四個發佈憑證的測試值：各不相同，才查得出是哪一個被印出來
TEST_CENTRAL_USERNAME="central-user-11111"
TEST_CENTRAL_PASSWORD="central-password-22222"
TEST_SIGNING_KEY="signing-key-33333"
TEST_SIGNING_KEY_PASSWORD="signing-password-44444"
POM_URL_PREFIX="https://repo1.maven.org/maven2/io/github/leoho0722/lkaikit"

# publish_mode：publish job 的環境：在 GitHub Actions 中，四個憑證都有值
publish_mode() {
  export GITHUB_ACTIONS=true
  export ORG_GRADLE_PROJECT_mavenCentralUsername="$TEST_CENTRAL_USERNAME"
  export ORG_GRADLE_PROJECT_mavenCentralPassword="$TEST_CENTRAL_PASSWORD"
  export ORG_GRADLE_PROJECT_signingInMemoryKey="$TEST_SIGNING_KEY"
  export ORG_GRADLE_PROJECT_signingInMemoryKeyPassword="$TEST_SIGNING_KEY_PASSWORD"
}

# prepared <計畫> <版號> [<Release Notes>]：prepare job 的輸出，依據的 commit 是目前的 HEAD
prepared() {
  export LKAI_RELEASE_PLAN="$1"
  export LKAI_RELEASE_VERSION="$2"
  LKAI_RELEASE_COMMIT="$(repo_git rev-parse HEAD)"
  export LKAI_RELEASE_COMMIT
  export LKAI_RELEASE_NOTES="${3:-- $2 的項目}"
}

# fixture_prepared_bump：升版的情境，已經準備好發佈 0.1.1
fixture_prepared_bump() {
  fixture_kotlin_version_bump
  publish_mode
  prepared version-bump 0.1.1 $'### 新功能\n\n- 測試用的項目'
}

# fixture_prepared_as_is：第一次發佈的情境（版號 0.1.0，沒有 Kotlin 版的 tag），已經準備好照原樣發佈
fixture_prepared_as_is() {
  new_kotlin_repo 0.1.0
  finish_kotlin_fixture
  publish_mode
  prepared release-as-is 0.1.0 "0.1.0 的說明"
}

# run_publish：在暫存 repo 的根目錄執行 kotlin-release.sh publish，結果同 run_cmd。PATH 最前面有一個 git 包裝：
# 每次 git push 在 calls.log 記一行「git push」，並先執行 BEFORE_PUSH 指定的 script（有設定時），再 exec 真正的 git
run_publish() {
  local wrapper_dir="$TEST_TMP/git-wrapper"
  REAL_GIT="$(command -v git)" || fail "找不到 git"
  export REAL_GIT
  mkdir -p "$wrapper_dir"
  cat >"$wrapper_dir/git" <<'WRAPPER_EOF'
#!/bin/bash
if [ "${1:-}" = "push" ]; then
  printf 'git push\n' >>"$FAKE_LOG_DIR/calls.log"
  if [ -n "${BEFORE_PUSH:-}" ]; then
    /bin/bash "$BEFORE_PUSH" || exit 1
  fi
fi
exec "$REAL_GIT" "$@"
WRAPPER_EOF
  chmod +x "$wrapper_dir/git"
  PATH="$wrapper_dir:$PATH" run_script "$KOTLIN_RELEASE_SCRIPT" publish
}

# write_main_mover <路徑>：寫出一個 script（MAIN_MOVER），每次執行都從另一個 clone 推一個改動 <路徑> 的 commit 到
# origin 的 main，並把那個 commit 記在 $TEST_TMP/moved-main.txt。交給 FAKE_GRADLEW_CHECK_HOOK 或 BEFORE_PUSH，
# 模擬執行期間 main 前進。用真正的 git，不經過 run_publish 的包裝
write_main_mover() {
  local real_git
  real_git="$(command -v git)" || fail "找不到 git"
  git clone -q "$TEST_REMOTE" "$TEST_TMP/other" || fail "無法 clone remote"
  MAIN_MOVER="$TEST_TMP/move-main.sh"
  cat >"$MAIN_MOVER" <<MOVER_EOF
set -e
cd "$TEST_TMP/other"
"$real_git" pull -q origin main
mkdir -p "\$(dirname "$1")"
printf '// 另一個變更\\n' >>"$1"
"$real_git" add -- "$1"
"$real_git" -c user.name="Other User" -c user.email="other@example.invalid" commit -q -m "chore: 另一個變更"
"$real_git" push -q origin main
"$real_git" rev-parse HEAD >"$TEST_TMP/moved-main.txt"
MOVER_EOF
}

# assert_nothing_published <失敗的步驟> <訊息要有的片段>：publish 以 1 結束，remote 沒有新的 commit 與 tag，
# 沒有上傳、沒有建立 Release，工作目錄回到 HEAD 的內容
assert_nothing_published() {
  assert_exit_code 1 "publish 的退出碼"
  assert_has_line "$TEST_STDOUT" "失敗的步驟：$1" "報告要寫出失敗的步驟"
  assert_file_contains "$TEST_STDERR" "$2" "訊息要說明原因"
  assert_repo_untouched
  assert_equals "0" "$(call_count "gradlew upload")" "不該上傳到 Maven Central"
  assert_no_release_created
}

# assert_refused <訊息要有的片段>：在發佈前的檢查就失敗，連測試都沒有執行
assert_refused() {
  assert_nothing_published "發佈前的檢查" "$1"
  assert_equals "0" "$(call_count "gradlew check")" "不該執行 gradlew"
  assert_equals "0" "$(call_count "git push")" "不該推送"
}

# assert_kotlin_version_commit <remote 上的 commit> <版號>：只改 kotlin/gradle.properties 與 kotlin/CHANGELOG.md，
# 訊息、author 與 committer 正確，內容是那一版的版號與條目
assert_kotlin_version_commit() {
  local commit="$1" version="$2"
  assert_equals "chore(kotlin): 版本號更新為 ${version}" "$(remote_git log -1 --format=%s "$commit")" "版號 commit 的訊息"
  assert_equals "${BOT_IDENTITY}|${BOT_IDENTITY}" "$(remote_git log -1 --format='%an|%ae|%cn|%ce' "$commit")" "author 與 committer"
  assert_equals $'kotlin/CHANGELOG.md\nkotlin/gradle.properties' "$(remote_git diff --name-only "${commit}^" "$commit")" "只改這兩個檔案"
  assert_contains "$(remote_git show "$commit:kotlin/gradle.properties")" "VERSION_NAME=${version}" "版號"
  remote_git show "$commit:kotlin/CHANGELOG.md" >"$TEST_TMP/pushed-changelog.md"
  run_script "$RELEASE_DIR/changelog.sh" get "$TEST_TMP/pushed-changelog.md" "$version"
  assert_exit_code 0 "推上去的 CHANGELOG 要有 $version 的條目"
  assert_equals "$LKAI_RELEASE_NOTES" "$(cat "$TEST_STDOUT")" "CHANGELOG 的條目就是 Release Notes"
}

# ---------------------------------------------------------------------------
# Checks before a Kotlin publication
# ---------------------------------------------------------------------------

# spectra-scenario: kotlin-release-automation / Refuse to publish before anything is written
# spectra-scenario: kotlin-release-automation / Refuse to publish before anything is written / states that are refused
test_kotlin_publish_refuses_a_missing_central_username() {
  fixture_prepared_bump
  export ORG_GRADLE_PROJECT_mavenCentralUsername=""

  run_publish

  assert_refused "ORG_GRADLE_PROJECT_mavenCentralUsername"
  assert_file_not_contains "$TEST_STDERR" "$TEST_CENTRAL_PASSWORD" "訊息不寫任何憑證的值"
}

# spectra-scenario: kotlin-release-automation / Refuse to publish before anything is written / states that are refused
test_kotlin_publish_refuses_a_missing_signing_key() {
  fixture_prepared_bump
  unset ORG_GRADLE_PROJECT_signingInMemoryKey

  run_publish

  assert_refused "ORG_GRADLE_PROJECT_signingInMemoryKey"
}

test_kotlin_publish_refuses_a_missing_central_password() {
  fixture_prepared_bump
  unset ORG_GRADLE_PROJECT_mavenCentralPassword

  run_publish

  assert_refused "ORG_GRADLE_PROJECT_mavenCentralPassword"
}

# 準備之後 main 又合併了會發版的變更：準備的 Release Notes 沒有它，等那次合併自己觸發的執行一起發佈
# spectra-scenario: kotlin-release-automation / Refuse to publish before anything is written / states that are refused
test_kotlin_publish_refuses_outdated_content() {
  fixture_prepared_bump
  commit_change "build(kotlin): 升級依賴" kotlin/gradle/libs.versions.toml
  finish_kotlin_fixture

  run_publish

  assert_refused "kotlin/gradle/libs.versions.toml"
}

# tag 只在 remote：這個 job 取得原始碼之後才出現，或重跑了已經推送過的 job
# spectra-scenario: kotlin-release-automation / Refuse to publish before anything is written / states that are refused
test_kotlin_publish_refuses_an_existing_tag() {
  fixture_prepared_bump
  repo_git push -q origin HEAD:refs/tags/kmp-0.1.1 || fail "無法推送 tag"
  snapshot_repo_state

  run_publish

  assert_refused "tag kmp-0.1.1 已經在"
}

# 重複使用已經發佈的版號：Maven Central 上的內容不是這次準備的內容，不能當成已經上傳
# spectra-scenario: kotlin-release-automation / Refuse to publish before anything is written / states that are refused
test_kotlin_publish_refuses_a_bump_to_a_published_version() {
  fixture_prepared_bump
  export FAKE_CURL_STATUS=200

  run_publish

  assert_refused "Maven Central 已經有 0.1.1"
  assert_file_contains "$TEST_STDERR" "換一個版號" "訊息要說明怎麼處理"
  assert_has_line "$FAKE_LOG_DIR/curl-1.args" "$POM_URL_PREFIX/0.1.1/lkaikit-0.1.1.pom" "查詢這個版號的 POM"
}

# spectra-scenario: kotlin-release-automation / Refuse to publish before anything is written / states that are refused
test_kotlin_publish_refuses_when_maven_central_cannot_be_queried() {
  fixture_prepared_bump
  export FAKE_CURL_STATUS=503

  run_publish

  assert_refused "503"
}

# 發佈失敗之後太早刪除 tag：那次上傳後來完成了，修正後的內容不能用同一個版號
# spectra-scenario: kotlin-release-automation / A version published before its tag was deleted is not reused
test_kotlin_publish_refuses_a_published_version_without_a_tag() {
  fixture_prepared_as_is
  export FAKE_CURL_STATUS=200

  run_publish

  assert_refused "Maven Central 已經有 0.1.0"
  assert_file_contains "$TEST_STDERR" "換一個版號" "訊息要說明怎麼處理"
}

# spectra-scenario: kotlin-release-automation / Refuse to publish before anything is written / states that are refused
test_kotlin_publish_refuses_to_run_outside_github_actions() {
  fixture_prepared_bump
  unset GITHUB_ACTIONS

  run_publish

  assert_exit_code 1 "publish 的退出碼"
  assert_file_contains "$TEST_STDERR" "只能在 GitHub Actions 中執行"
  assert_repo_untouched
  assert_file_not_contains "$FAKE_LOG_DIR/calls.log" "gradlew" "不該執行 gradlew"
  assert_no_release_created
}

# prepare 沒有要發佈的計畫，或輸出沒有傳進來：不猜測，直接失敗
test_kotlin_publish_refuses_incomplete_preparation() {
  fixture_prepared_bump

  LKAI_RELEASE_PLAN=nothing-to-release run_publish
  assert_refused "LKAI_RELEASE_PLAN"
  LKAI_RELEASE_VERSION=0.1 run_publish
  assert_refused "LKAI_RELEASE_VERSION"
  LKAI_RELEASE_COMMIT=HEAD run_publish
  assert_refused "LKAI_RELEASE_COMMIT"
  LKAI_RELEASE_NOTES=$' \n' run_publish
  assert_refused "LKAI_RELEASE_NOTES"
}

# spectra-scenario: kotlin-release-automation / Unrelated commits after the preparation
test_kotlin_publish_continues_after_an_unrelated_commit() {
  fixture_prepared_bump
  commit_change "chore: 版本號更新為 0.3.2" Sources/LKAICore/LKAIKitInfo.swift
  finish_kotlin_fixture
  local tip
  tip="$(repo_git rev-parse HEAD)"

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  local pushed
  pushed="$(remote_git rev-parse refs/heads/main)"
  assert_equals "$tip" "$(remote_git rev-parse "${pushed}^")" "版號 commit 接在 main 最新的 commit 後面"
  assert_kotlin_version_commit "$pushed" 0.1.1
}

# ---------------------------------------------------------------------------
# Kotlin version commit, tag and publication：到推送為止
# ---------------------------------------------------------------------------

# spectra-scenario: kotlin-release-automation / Publish a Kotlin version as it is
test_kotlin_publish_as_is_pushes_only_the_tag() {
  fixture_prepared_as_is
  local tip
  tip="$(remote_git rev-parse refs/heads/main)"

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  assert_equals "$tip" "$(remote_tag_commit kmp-0.1.0)" "tag 指向 main 最新的 commit"
  assert_equals "$tip" "$(remote_git rev-parse refs/heads/main)" "remote 的 main 沒有新的 commit"
  assert_equals "1" "$(call_count "gradlew check")" "推送之前執行測試與試簽章"
  assert_calls_in_order "gradlew check" "git push"
}

# spectra-scenario: kotlin-release-automation / The checks fail before the push
test_kotlin_publish_failed_checks_leave_everything_unchanged() {
  fixture_prepared_bump
  export FAKE_GRADLEW_CHECK_EXIT=1

  run_publish

  assert_nothing_published "測試與試簽章" "gradlew"
  assert_equals "0" "$(call_count "git push")" "不該推送"
  assert_equals "" "$(remote_tag_commit kmp-0.1.1)" "remote 沒有 tag"
}

# 測試與試簽章看得到新的版號與條目，而且在暫存的 Maven 資料夾，不動使用者的 ~/.m2
test_kotlin_publish_checks_the_new_version_in_a_temporary_repository() {
  fixture_prepared_bump

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  assert_file_equals "$FAKE_LOG_DIR/gradlew-1.version" '0.1.1\n'
  assert_file_contains "$FAKE_LOG_DIR/gradlew-1.args" "-Dmaven.repo.local=${RUNNER_TEMP:-${TMPDIR:-/tmp}}" "要用暫存的資料夾"
}

# 生效的版號和 gradle.properties 不同（例如 runner 的設定蓋過它）：在推送之前發現
test_kotlin_publish_fails_when_the_built_version_differs() {
  fixture_prepared_bump
  export FAKE_GRADLEW_LOCAL_VERSION=0.9.9

  run_publish

  assert_nothing_published "測試與試簽章" "0.1.1"
}

# 沒有寫出簽章：金鑰沒有被 plugin 讀到，上傳一定會失敗，在推送之前發現
test_kotlin_publish_fails_when_the_local_publication_is_not_signed() {
  fixture_prepared_bump
  export FAKE_GRADLEW_UNSIGNED=true

  run_publish

  assert_nothing_published "測試與試簽章" "簽章"
}

# CHANGELOG 已經有同一個版號的條目（準備之後才加上，它不是會發版的檔案）：還原版號檔再失敗
test_kotlin_publish_fails_when_the_changelog_already_has_the_version() {
  fixture_prepared_bump
  commit_change $'\n## 0.1.1\n\n- 手寫的條目' kotlin/CHANGELOG.md
  finish_kotlin_fixture

  run_publish

  assert_nothing_published "修改版號" "0.1.1"
}

# spectra-scenario: kotlin-release-automation / A Swift version commit reaches main while the checks run
test_kotlin_publish_retries_after_a_swift_version_commit() {
  fixture_prepared_bump
  write_main_mover Sources/LKAICore/LKAIKitInfo.swift
  export FAKE_GRADLEW_CHECK_HOOK="$MAIN_MOVER"

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  local pushed swift_commit
  pushed="$(remote_git rev-parse refs/heads/main)"
  swift_commit="$(cat "$TEST_TMP/moved-main.txt")"
  assert_equals "2" "$(call_count "git push")" "第一次被拒絕，第二次成功"
  assert_equals "$swift_commit" "$(remote_git rev-parse "${pushed}^")" "版號 commit 接在 Swift 版的 commit 後面"
  assert_kotlin_version_commit "$pushed" 0.1.1
  assert_equals "$pushed" "$(remote_tag_commit kmp-0.1.1)" "tag 指向推上去的版號 commit"
  assert_equals "1" "$(call_count "gradlew check")" "測試只執行一次"
  assert_equals "2" "$(call_count "curl")" "每次推送之前都重做全部的檢查，包括查詢 Maven Central"
}

# assert_push_failed <推送的次數> <訊息要有的片段>：推送失敗，remote 沒有版號 commit 與 tag，沒有上傳
assert_push_failed() {
  assert_exit_code 1 "publish 的退出碼"
  assert_equals "$1" "$(call_count "git push")" "推送的次數"
  assert_file_contains "$TEST_STDERR" "$2" "訊息要說明原因"
  assert_equals "" "$(remote_tag_commit kmp-0.1.1)" "remote 沒有 tag"
  assert_equals "0" "$(remote_git log --format=%s refs/heads/main | grep -c '版本號更新為')" "remote 沒有版號 commit"
  assert_equals "0" "$(call_count "gradlew upload")" "不該上傳到 Maven Central"
  assert_no_release_created
}

# spectra-scenario: kotlin-release-automation / The push cannot succeed
# spectra-scenario: kotlin-release-automation / The push cannot succeed / rejected pushes
test_kotlin_publish_stops_when_the_content_becomes_outdated_before_the_push() {
  fixture_prepared_bump
  write_main_mover kotlin/lkaikit/build.gradle.kts
  export FAKE_GRADLEW_CHECK_HOOK="$MAIN_MOVER"

  run_publish

  assert_push_failed 1 "kotlin/lkaikit/build.gradle.kts"
}

# 例如 main 之後加上了 branch protection
# spectra-scenario: kotlin-release-automation / The push cannot succeed / rejected pushes
test_kotlin_publish_does_not_retry_when_main_did_not_move() {
  fixture_prepared_bump
  mkdir -p "$TEST_REMOTE/hooks"
  printf '#!/bin/sh\nexit 1\n' >"$TEST_REMOTE/hooks/pre-receive"
  chmod +x "$TEST_REMOTE/hooks/pre-receive"

  run_publish

  assert_push_failed 1 "沒有新的 commit"
  assert_repo_untouched
}

# spectra-scenario: kotlin-release-automation / The push cannot succeed / rejected pushes
test_kotlin_publish_gives_up_after_three_rejected_pushes() {
  fixture_prepared_bump
  write_main_mover README.md
  export BEFORE_PUSH="$MAIN_MOVER"

  run_publish

  assert_push_failed 3 "3 次"
  assert_equals "1" "$(call_count "gradlew check")" "測試只執行一次"
}

# ---------------------------------------------------------------------------
# Kotlin version commit, tag and publication：上傳、接續、Release 與下一次執行
# ---------------------------------------------------------------------------

# fixture_prepared_resume：上次發佈 0.1.1 時，推送之後沒有完成：tag kmp-0.1.1 在 origin，沒有 Release。
# 參數是 tag 之後的 commit 改動的檔案，沒有參數時 tag 就在 main 最新的 commit。已經準備好接續發佈
fixture_prepared_resume() {
  new_kotlin_repo 0.1.1
  make_version_tag kmp-0.1.1 no-release
  if [ $# -gt 0 ]; then
    commit_change "chore: tag 之後的變更" "$1"
  fi
  finish_kotlin_fixture
  publish_mode
  prepared resume 0.1.1 "0.1.1 的說明"
}

# assert_kotlin_release <版號>：以 --verify-tag 與 --latest=false 建立這個版號的 Release，標題是 tag，內容是 Release Notes
assert_kotlin_release() {
  local args="$FAKE_LOG_DIR/gh-release-create-1.args" record="$FAKE_LOG_DIR/releases/kmp-$1"
  assert_has_line "$args" "--verify-tag"
  assert_has_line "$args" "--latest=false"
  assert_equals "kmp-$1" "$(cat "$record/title")" "Release 的標題"
  assert_equals "$LKAI_RELEASE_NOTES" "$(cat "$record/notes")" "Release 的內容"
}

# spectra-scenario: kotlin-release-automation / Publish a Kotlin version bump
test_kotlin_publish_version_bump_completes_every_step() {
  fixture_prepared_bump
  local tip
  tip="$(repo_git rev-parse HEAD)"

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  assert_has_line "$TEST_STDOUT" "計畫：version-bump"
  assert_has_line "$TEST_STDOUT" "新版號：0.1.1"
  local pushed
  pushed="$(remote_git rev-parse refs/heads/main)"
  assert_equals "$tip" "$(remote_git rev-parse "${pushed}^")" "remote 的 main 多一個 commit"
  assert_kotlin_version_commit "$pushed" 0.1.1
  assert_equals "$pushed" "$(remote_tag_commit kmp-0.1.1)" "tag 指向版號 commit"
  assert_calls_in_order "curl" "gradlew check" "git push" "gradlew upload" "gh release-create kmp-0.1.1"
  assert_equals "1" "$(call_count "curl")" "推送之前查過，上傳之前不再查"
  assert_file_equals "$FAKE_LOG_DIR/gradlew-2.commit" "$pushed\n" "上傳的是 tag 的 commit"
  assert_kotlin_release 0.1.1
  assert_has_line "$FAKE_LOG_DIR/curl-1.args" "$POM_URL_PREFIX/0.1.1/lkaikit-0.1.1.pom" "查詢這個版號的 POM"
  assert_equals "0" "$(call_count "gh workflow-run kotlin-release.yml")" "不是接續發佈，不開始下一次執行"
}

# spectra-scenario: kotlin-release-automation / Resume after a failed upload
test_kotlin_publish_resume_uploads_the_tagged_commit() {
  fixture_prepared_resume kotlin/lkaikit/build.gradle.kts

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  assert_equals "1" "$(call_count "gradlew upload")" "上傳一次"
  assert_file_equals "$FAKE_LOG_DIR/gradlew-1.commit" "$(remote_tag_commit kmp-0.1.1)\n" "上傳的是 tag 的 commit，不是 main 最新的 commit"
  assert_kotlin_release 0.1.1
  assert_equals "0" "$(call_count "git push")" "不推送任何東西"
  assert_repo_untouched
  assert_equals "1" "$(call_count "gh workflow-run kotlin-release.yml")" "開始下一次執行一次"
  assert_calls_in_order "gradlew upload" "gh release-create kmp-0.1.1" "gh workflow-run kotlin-release.yml"
  assert_file_equals "$FAKE_LOG_DIR/gh-workflow-run-1.args" 'kotlin-release.yml\n--ref\nmain\n' "在 main 以預設的輸入執行"
}

# spectra-scenario: kotlin-release-automation / Resume after a failed release creation
test_kotlin_publish_resume_only_creates_the_release() {
  fixture_prepared_resume
  export FAKE_CURL_STATUS=200

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  assert_equals "0" "$(call_count "gradlew upload")" "已經在 Maven Central 上，不上傳"
  assert_kotlin_release 0.1.1
  assert_repo_untouched
  assert_equals "0" "$(call_count "gh workflow-run kotlin-release.yml")" "沒有還沒發佈的變更，不開始下一次執行"
}

# 接續發佈期間才合併的變更也算：比較的是 remote 最新的 main，不是這個 job 取得的 main
test_kotlin_publish_resume_sees_changes_merged_during_the_upload() {
  fixture_prepared_resume
  write_main_mover kotlin/lkaikit/build.gradle.kts
  "$BASH" "$MAIN_MOVER" || fail "無法讓 main 前進"

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  assert_equals "1" "$(call_count "gh workflow-run kotlin-release.yml")" "開始下一次執行"
}

# 只有不會發版的檔案不同：不開始下一次執行
test_kotlin_publish_resume_ignores_unrelated_later_changes() {
  fixture_prepared_resume Sources/LKAICore/LKAIKitInfo.swift

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  assert_kotlin_release 0.1.1
  assert_equals "0" "$(call_count "gh workflow-run kotlin-release.yml")" "不開始下一次執行"
}

# 舊的那一版已經完成，只有下一次執行沒有開始：以失敗結束，才有人知道要手動執行
test_kotlin_publish_fails_when_the_next_run_cannot_start() {
  fixture_prepared_resume kotlin/lkaikit/build.gradle.kts
  export FAKE_GH_WORKFLOW_EXIT=1

  run_publish

  assert_exit_code 1 "publish 的退出碼"
  assert_has_line "$TEST_STDOUT" "失敗的步驟：開始下一次執行"
  assert_kotlin_release 0.1.1
  assert_file_contains "$TEST_STDERR" "kmp-0.1.1 已經發佈完成" "訊息要說明這一版沒有問題"
}

# assert_nothing_uploaded：在查詢 Maven Central 時失敗，沒有上傳，沒有建立 Release
assert_nothing_uploaded() {
  assert_exit_code 1 "publish 的退出碼"
  assert_has_line "$TEST_STDOUT" "失敗的步驟：上傳到 Maven Central"
  assert_equals "0" "$(call_count "gradlew upload")" "不該上傳"
  assert_no_release_created
}

# spectra-scenario: kotlin-release-automation / Maven Central cannot be queried
test_kotlin_publish_stops_when_maven_central_answers_with_an_error() {
  fixture_prepared_resume
  export FAKE_CURL_STATUS=503

  run_publish

  assert_nothing_uploaded
  assert_file_contains "$TEST_STDERR" "503"
}

test_kotlin_publish_stops_when_maven_central_is_unreachable() {
  fixture_prepared_resume
  export FAKE_CURL_EXIT=28

  run_publish

  assert_nothing_uploaded
}

# 推送之後上傳失敗：tag 留著，沒有 Release，下一次執行的計畫是 resume
test_kotlin_publish_failed_upload_leaves_a_resumable_tag() {
  fixture_prepared_bump
  export FAKE_GRADLEW_UPLOAD_EXIT=1

  run_publish

  assert_exit_code 1 "publish 的退出碼"
  assert_has_line "$TEST_STDOUT" "失敗的步驟：上傳到 Maven Central"
  assert_equals "$(remote_git rev-parse refs/heads/main)" "$(remote_tag_commit kmp-0.1.1)" "tag 留在版號 commit 上"
  assert_no_release_created
  assert_file_contains "$TEST_STDERR" "版本已經存在" "Central 拒絕重複的版本時，不能直接重新執行"
  run_prepare
  assert_has_line "$TEST_STDOUT" "計畫：resume" "下一次執行接續發佈"
}

test_kotlin_publish_failed_release_creation_fails_the_run() {
  fixture_prepared_as_is
  export FAKE_GH_CREATE_EXIT=1

  run_publish

  assert_exit_code 1 "publish 的退出碼"
  assert_has_line "$TEST_STDOUT" "失敗的步驟：建立 Release"
  assert_equals "1" "$(call_count "gradlew upload")" "已經上傳"
}

# ---------------------------------------------------------------------------
# Kotlin GitHub Release
# ---------------------------------------------------------------------------

# spectra-scenario: kotlin-release-automation / The Swift release stays the latest
test_kotlin_publish_does_not_mark_the_release_as_latest() {
  fixture_prepared_as_is
  mkdir -p "$FAKE_LOG_DIR/releases/0.3.1"

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  assert_equals "kmp-0.1.0" "$(head -n 1 "$FAKE_LOG_DIR/gh-release-create-1.args")" "Release 的 tag"
  assert_kotlin_release 0.1.0
}

# ---------------------------------------------------------------------------
# Kotlin publishing credentials stay in the environment
# ---------------------------------------------------------------------------

# assert_no_credential_anywhere：假指令記錄的每個檔案、stdout、stderr 與 job summary 都沒有任何一個憑證的值
assert_no_credential_anywhere() {
  local value file
  for value in "$TEST_CENTRAL_USERNAME" "$TEST_CENTRAL_PASSWORD" "$TEST_SIGNING_KEY" "$TEST_SIGNING_KEY_PASSWORD" "$GH_TOKEN"; do
    assert_has_no_credential "$TEST_STDOUT" "$value"
    assert_has_no_credential "$TEST_STDERR" "$value"
    assert_has_no_credential "$SUMMARY_FILE" "$value"
    while IFS= read -r file; do
      assert_has_no_credential "$file" "$value"
    done < <(find "$FAKE_LOG_DIR" -type f)
  done
}

# spectra-scenario: kotlin-release-automation / Inspect the output of a publication
test_kotlin_publish_never_writes_a_credential() {
  fixture_prepared_bump
  use_step_summary
  export GH_TOKEN="github-token-55555"

  run_publish

  assert_exit_code 0 "publish 的退出碼"
  assert_kotlin_release 0.1.1
  assert_no_credential_anywhere
}

test_kotlin_publish_never_writes_a_credential_when_the_upload_fails() {
  fixture_prepared_bump
  use_step_summary
  export GH_TOKEN="github-token-55555"
  export FAKE_GRADLEW_UPLOAD_EXIT=1

  run_publish

  assert_exit_code 1 "publish 的退出碼"
  assert_no_credential_anywhere
}

# ---------------------------------------------------------------------------
# Kotlin release workflow
# ---------------------------------------------------------------------------

# kotlin-release.yml 把 prepare 的輸出與 secrets 以 env 傳給 kotlin-release.sh publish。名稱分別寫在幾個地方，沒有
# 編譯器把它們綁在一起：打錯 publish 這個輸出時 publish job 只會被略過，看起來像沒有東西要發佈，所以逐行檢查

# read_workflow_job <job> <輸出檔>：把 kotlin-release.yml 中一個 job 的內容（到下一個 job 為止）寫到輸出檔，
# 去掉註解行與每行前面的空白
read_workflow_job() {
  awk -v header="  $1:" '
    $0 == header { inside = 1; next }
    inside && /^  ?[^ #]/ { exit }
    inside && !/^ *(#|$)/ { sub(/^ +/, ""); print }
  ' "$KOTLIN_WORKFLOW" >"$2" || fail "無法讀取 kotlin-release.yml"
  if [ ! -s "$2" ]; then
    fail "kotlin-release.yml 沒有 job：$1"
  fi
}

# job_secrets <read_workflow_job 的輸出檔>：這個 job 用到的 secrets 的名稱，排序後每行一個
job_secrets() {
  grep -o 'secrets[.][A-Za-z0-9_]*' "$1" | sed 's/^secrets[.]//' | sort -u
}

# spectra-scenario: kotlin-release-automation / Inspect the credentials of each job
test_kotlin_workflow_gives_each_job_only_its_own_credentials() {
  read_workflow_job prepare "$TEST_TMP/prepare.txt"
  read_workflow_job publish "$TEST_TMP/publish.txt"

  assert_equals $'ANTHROPIC_FEDERATION_RULE_ID\nANTHROPIC_ORGANIZATION_ID\nLKAI_GEMINI_API_KEY\nLKAI_OPENAI_API_KEY' \
    "$(job_secrets "$TEST_TMP/prepare.txt")" "prepare 只有 AI 的憑證"
  assert_equals $'MAVEN_CENTRAL_PASSWORD\nMAVEN_CENTRAL_USERNAME\nSIGNING_IN_MEMORY_KEY\nSIGNING_IN_MEMORY_KEY_PASSWORD' \
    "$(job_secrets "$TEST_TMP/publish.txt")" "publish 只有發佈的憑證"
  # 兩個 job 以外沒有 secrets（workflow 層級的 env 會傳給每個 job），也沒有把全部 secrets 一次交出去的寫法
  assert_equals "8" "$(grep -v '^ *#' "$KOTLIN_WORKFLOW" | grep -c 'secrets')" "整個檔案用到 secrets 的行數"
}

# id-token 只給 prepare：能換發 access token 的 job 沒有寫入 repo 的權限，執行 Gradle plugin 的 job 不能換發
# spectra-scenario: release-automation / Only the two release jobs can request an OIDC token
test_kotlin_workflow_grants_the_id_token_permission_only_to_prepare() {
  read_workflow_job prepare "$TEST_TMP/prepare.txt"
  read_workflow_job publish "$TEST_TMP/publish.txt"

  assert_equals $'contents: read\nid-token: write' "$(grep -E '^[a-z-]+: (read|write)$' "$TEST_TMP/prepare.txt")" "prepare 的權限"
  assert_equals "0" "$(grep -c 'id-token' "$TEST_TMP/publish.txt")" "publish 不能取得 OIDC token"
}

# 發佈的憑證是 environment 的 secrets，只有 main 能用：environment 名稱打錯時，GitHub 會自動建立一個空的
test_kotlin_workflow_publishes_from_the_protected_environment() {
  read_workflow_job prepare "$TEST_TMP/prepare.txt"
  read_workflow_job publish "$TEST_TMP/publish.txt"

  assert_has_line "$TEST_TMP/publish.txt" "environment: maven-central"
  assert_equals "0" "$(grep -c '^environment:' "$TEST_TMP/prepare.txt")" "prepare 不使用 environment"
}

test_kotlin_workflow_passes_the_prepared_plan_to_the_publish_job() {
  local name
  read_workflow_job prepare "$TEST_TMP/prepare.txt"
  read_workflow_job publish "$TEST_TMP/publish.txt"

  assert_has_line "$TEST_TMP/prepare.txt" "id: plan"
  for name in publish plan version commit notes; do
    assert_has_line "$TEST_TMP/prepare.txt" "$name: \${{ steps.plan.outputs.$name }}"
  done
  assert_has_line "$TEST_TMP/publish.txt" "needs: prepare"
  assert_has_line "$TEST_TMP/publish.txt" "if: needs.prepare.outputs.publish == 'true'"
  assert_has_line "$TEST_TMP/publish.txt" "LKAI_RELEASE_PLAN: \${{ needs.prepare.outputs.plan }}"
  assert_has_line "$TEST_TMP/publish.txt" "LKAI_RELEASE_VERSION: \${{ needs.prepare.outputs.version }}"
  assert_has_line "$TEST_TMP/publish.txt" "LKAI_RELEASE_COMMIT: \${{ needs.prepare.outputs.commit }}"
  assert_has_line "$TEST_TMP/publish.txt" "LKAI_RELEASE_NOTES: \${{ needs.prepare.outputs.notes }}"
}

test_kotlin_workflow_maps_the_publishing_secrets() {
  read_workflow_job publish "$TEST_TMP/publish.txt"

  assert_has_line "$TEST_TMP/publish.txt" "ORG_GRADLE_PROJECT_mavenCentralUsername: \${{ secrets.MAVEN_CENTRAL_USERNAME }}"
  assert_has_line "$TEST_TMP/publish.txt" "ORG_GRADLE_PROJECT_mavenCentralPassword: \${{ secrets.MAVEN_CENTRAL_PASSWORD }}"
  assert_has_line "$TEST_TMP/publish.txt" "ORG_GRADLE_PROJECT_signingInMemoryKey: \${{ secrets.SIGNING_IN_MEMORY_KEY }}"
  assert_has_line "$TEST_TMP/publish.txt" "ORG_GRADLE_PROJECT_signingInMemoryKeyPassword: \${{ secrets.SIGNING_IN_MEMORY_KEY_PASSWORD }}"
}

# 接續發佈之後開始下一次執行時，script 用的檔名就是這個 workflow
test_kotlin_release_starts_its_own_workflow() {
  assert_has_line "$KOTLIN_RELEASE_SCRIPT" "workflow_file=\"$(basename "$KOTLIN_WORKFLOW")\""
}

test_kotlin_release_rejects_wrong_usage() {
  fixture_kotlin_version_bump

  run_script "$KOTLIN_RELEASE_SCRIPT"
  assert_exit_code 1 "沒有子指令"
  assert_file_contains "$TEST_STDERR" "用法"
  run_script "$KOTLIN_RELEASE_SCRIPT" release
  assert_exit_code 1 "不認得的子指令"
  run_script "$KOTLIN_RELEASE_SCRIPT" prepare extra
  assert_exit_code 1 "多了引數"
  assert_repo_untouched
}
