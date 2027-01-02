#!/usr/bin/env bash
# helpers.sh：發版 script 的測試共用的函式，由 run-tests.sh 在每個測試的 subshell 內載入，不單獨執行。
#
# - 斷言失敗時，fail 把說明印到 stderr 並以 1 結束目前的 subshell：run-tests.sh 以這個退出碼判斷
#   測試失敗，說明會連同測試的其他輸出，一起在失敗時印出。所以斷言要直接寫在測試函式裡，
#   不要放在 $(...) 或管線中（那樣只會結束那一層的 subshell）。
# - 測試函式最後一個指令的退出碼就是測試的結果，結尾不要留會失敗的指令（例如結果為 false 的 [ ]）。
# - 這裡的函式不以 test_ 開頭，才不會被 run-tests.sh 當成測試。
# - 不印出任何環境變數的值。
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。

TESTS_DIR="${TESTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
# .github/scripts/release：受測的 script 所在的資料夾
RELEASE_DIR="$(cd "$TESTS_DIR/.." && pwd)"
# 本 repo 的根目錄：暫存 git repo 以這裡真正的 LKAIKitInfo.swift 建立
REPO_ROOT="$(cd "$RELEASE_DIR/../../.." && pwd)"
FAKES_DIR="$TESTS_DIR/fakes"

# 測試用的 git 身分：只用於建立測試的 commit，不用 GIT_AUTHOR_* 等環境變數，
# 免得蓋過受測的 script 自己指定的身分
TEST_GIT_NAME="Test User"
TEST_GIT_EMAIL="test@example.invalid"

# 換發 Anthropic 的 access token 用的假值，以及假的 curl 發出的兩種 token 共同的片段
TEST_FEDERATION_RULE_ID="fdrl_test-rule"
TEST_ORGANIZATION_ID="00000000-0000-0000-0000-000000000000"
TEST_OIDC_REQUEST_TOKEN="test-oidc-request-token"
TEST_OIDC_TOKEN_PART="test-oidc-token"
TEST_ACCESS_TOKEN_PART="test-access-token"

# ---------------------------------------------------------------------------
# 斷言
# ---------------------------------------------------------------------------

# fail <說明> [<補充的行>...]：把斷言失敗的說明與補充的行印到 stderr，並以 1 結束目前的 subshell
fail() {
  local line
  printf '斷言失敗：%s\n' "$1" >&2
  shift
  for line in "$@"; do
    printf '  %s\n' "$line" >&2
  done
  exit 1
}

# assert_equals <預期> <實際> [<說明>]
assert_equals() {
  if [ "$1" != "$2" ]; then
    fail "${3:-兩個值不相等}" "預期：$1" "實際：$2"
  fi
}

# assert_contains <內容> <片段> [<說明>]：內容含有片段
assert_contains() {
  case "$1" in
    *"$2"*) ;;
    *) fail "${3:-內容不含指定的片段}" "片段：$2" "內容：$1" ;;
  esac
}

# assert_not_contains <內容> <片段> [<說明>]：內容不含片段
assert_not_contains() {
  case "$1" in
    *"$2"*) fail "${3:-內容含有不該出現的片段}" "片段：$2" "內容：$1" ;;
  esac
}

# assert_exit_code <預期的退出碼> [<說明>]：和最近一次 run_cmd 的退出碼（RC）比對
assert_exit_code() {
  assert_equals "$1" "$RC" "${2:-退出碼不符}"
}

# assert_exit_code_nonzero [<說明>]：最近一次 run_cmd 的退出碼不是 0
assert_exit_code_nonzero() {
  if [ "$RC" -eq 0 ]; then
    fail "${1:-退出碼應該不是 0}" "實際：$RC"
  fi
}

# show_file <檔案>：把檔案的前 2000 個 byte 轉成可見的字元（cat -v），失敗時附在說明後面
show_file() {
  if [ -f "$1" ]; then
    head -c 2000 "$1" | cat -v
  else
    printf '（檔案不存在）'
  fi
}

# assert_file_equals <檔案> <預期的內容>：逐 byte 比對。預期的內容以 printf 的 %b 解讀，
# 所以可以寫 '0.2.0\n'、'a\r\n'
assert_file_equals() {
  local expected_file="$TEST_TMP/expected-content"
  printf '%b' "$2" >"$expected_file"
  if ! cmp -s "$1" "$expected_file"; then
    fail "檔案的內容不符：$1" "預期（cat -v）：$(show_file "$expected_file")" "實際（cat -v）：$(show_file "$1")"
  fi
}

# assert_file_empty <檔案> [<說明>]：檔案存在而且沒有內容
assert_file_empty() {
  if [ ! -f "$1" ] || [ -s "$1" ]; then
    fail "${2:-檔案應該是空的}：$1" "實際（cat -v）：$(show_file "$1")"
  fi
}

# assert_file_not_empty <檔案> [<說明>]：檔案存在而且有內容
assert_file_not_empty() {
  if [ ! -s "$1" ]; then
    fail "${2:-檔案應該有內容}：$1"
  fi
}

# assert_file_contains <檔案> <片段> [<說明>]：檔案含有片段（原樣比對，不是正規表示式）
assert_file_contains() {
  if ! grep -F -q -- "$2" "$1" 2>/dev/null; then
    fail "${3:-檔案不含指定的片段}：$1" "片段：$2" "內容（cat -v）：$(show_file "$1")"
  fi
}

# assert_file_not_contains <檔案> <片段> [<說明>]：檔案不含片段（檔案不存在也算不含）
assert_file_not_contains() {
  if grep -F -q -- "$2" "$1" 2>/dev/null; then
    fail "${3:-檔案含有不該出現的片段}：$1" "片段：$2" "內容（cat -v）：$(show_file "$1")"
  fi
}

# ---------------------------------------------------------------------------
# 執行受測的指令
# ---------------------------------------------------------------------------

# run_cmd <指令> [<引數>...]：執行指令，stdout 與 stderr 各收進檔案，不印出來。
# 結果放在 TEST_STDOUT、TEST_STDERR（檔案路徑）與 RC（退出碼）。
run_cmd() {
  mkdir -p "$TEST_TMP/out"
  TEST_STDOUT="$TEST_TMP/out/stdout"
  TEST_STDERR="$TEST_TMP/out/stderr"
  RC=0
  "$@" >"$TEST_STDOUT" 2>"$TEST_STDERR" || RC=$?
}

# run_script <script> [<引數>...]：以執行這些測試的 bash 執行 script，結果同 run_cmd
run_script() {
  local script="$1"
  shift
  run_cmd "$BASH" "$script" "$@"
}

# ---------------------------------------------------------------------------
# 假的指令
# ---------------------------------------------------------------------------

# use_fakes：建立這個測試專用的 FAKE_LOG_DIR（假的 lkai、gh、swift 把引數、prompt 與 Release 紀錄
# 寫在那裡）與 FAKE_CREDENTIALS_DIR（憑證的記錄，刻意放在 FAKE_LOG_DIR 以外，見 fake-common.sh）。fakes 資料夾本來就由 run-tests.sh 放在每個測試的 PATH 最前面，這裡只在它不在的時候補上。
use_fakes() {
  FAKE_LOG_DIR="$TEST_TMP/fake-log"
  mkdir -p "$FAKE_LOG_DIR/releases"
  export FAKE_LOG_DIR
  FAKE_CREDENTIALS_DIR="$TEST_TMP/fake-credentials"
  mkdir -p "$FAKE_CREDENTIALS_DIR"
  export FAKE_CREDENTIALS_DIR
  case ":$PATH:" in
    ":$FAKES_DIR:"*) ;;
    *)
      PATH="$FAKES_DIR:$PATH"
      export PATH
      ;;
  esac
}

# write_release_record <tag>：在 FAKE_LOG_DIR 寫下這個 tag 的 Release 紀錄，
# 假的 gh release list 會列出它
write_release_record() {
  [ -n "${FAKE_LOG_DIR:-}" ] || fail "FAKE_LOG_DIR 沒有設定，請先呼叫 use_fakes"
  mkdir -p "$FAKE_LOG_DIR/releases/$1" || fail "無法建立 Release 紀錄：$1"
  printf '%s\n' "$1" >"$FAKE_LOG_DIR/releases/$1/title"
  : >"$FAKE_LOG_DIR/releases/$1/notes"
}

# ---------------------------------------------------------------------------
# 暫存的 git repo
# ---------------------------------------------------------------------------

# repo_git <git 的引數>...：在暫存 repo（TEST_REPO）內以測試用的身分執行 git
repo_git() {
  git -C "$TEST_REPO" -c user.name="$TEST_GIT_NAME" -c user.email="$TEST_GIT_EMAIL" "$@"
}

# make_test_repo：建立暫存的 git repo 與作為 origin 的 bare repo。
#   TEST_REPO   = $TEST_TMP/work，第一個 commit 只有本 repo 真正的 Sources/LKAICore/LKAIKitInfo.swift
#   TEST_REMOTE = $TEST_TMP/origin.git，已推上 main
# 分支一律是 main。結束時目前的資料夾是 TEST_REPO（release.sh 在 repo 的根目錄執行）。
make_test_repo() {
  TEST_REPO="$TEST_TMP/work"
  TEST_REMOTE="$TEST_TMP/origin.git"
  local source_file="Sources/LKAICore/LKAIKitInfo.swift"

  git -c init.defaultBranch=main init -q --bare "$TEST_REMOTE" || fail "無法建立 bare repo"
  git -C "$TEST_REMOTE" symbolic-ref HEAD refs/heads/main || fail "無法設定 bare repo 的 HEAD"
  git -c init.defaultBranch=main init -q "$TEST_REPO" || fail "無法建立暫存 repo"
  git -C "$TEST_REPO" symbolic-ref HEAD refs/heads/main || fail "無法設定暫存 repo 的 HEAD"

  mkdir -p "$TEST_REPO/$(dirname "$source_file")"
  cp "$REPO_ROOT/$source_file" "$TEST_REPO/$source_file" || fail "找不到 $REPO_ROOT/$source_file"
  repo_git add -- "$source_file" || fail "git add 失敗"
  repo_git commit -q -m "chore: 建立測試用的 repo" || fail "第一個 commit 失敗"
  repo_git remote add origin "$TEST_REMOTE" || fail "無法加入 origin"
  repo_git push -q origin main || fail "無法把 main 推上 origin"
  cd "$TEST_REPO" || fail "無法進入暫存 repo"
}

# commit_change <訊息> <路徑>：在暫存 repo 內把一行文字附加到 <路徑>（不存在就建立，包含上層資料夾），
# 再以測試用的身分 commit。不推到 origin；需要時呼叫 push_main。
commit_change() {
  mkdir -p "$TEST_REPO/$(dirname "$2")"
  printf '%s\n' "$1" >>"$TEST_REPO/$2"
  repo_git add -- "$2" || fail "git add 失敗：$2"
  repo_git commit -q -m "$1" || fail "git commit 失敗：$1"
}

# commit_version <版號>：把暫存 repo 的 Sources/LKAICore/LKAIKitInfo.swift 的版號改成 <版號>
# （用 package-version.sh set）並 commit，訊息是「chore: 版本號更新為 <版號>」。不推到 origin。
# 檔案的版號本來就是 <版號> 時什麼都不做：真正的 LKAIKitInfo.swift 的版號之後會被發版流程升版，
# 測試要的是固定的版號，不能假設複製來的檔案是哪一版。
commit_version() {
  local version_file="Sources/LKAICore/LKAIKitInfo.swift"
  "$BASH" "$RELEASE_DIR/package-version.sh" set "$TEST_REPO/$version_file" "$1" ||
    fail "無法把版號改成 $1"
  if [ -n "$(repo_git status --porcelain -- "$version_file")" ]; then
    repo_git add -- "$version_file" || fail "git add 失敗：$version_file"
    repo_git commit -q -m "chore: 版本號更新為 $1" || fail "git commit 失敗：版本 $1"
  fi
}

# push_main：把暫存 repo 的 main 推到 origin
push_main() {
  repo_git push -q origin main || fail "無法把 main 推上 origin"
}

# make_version_tag <版本> [with-release|no-release]：在暫存 repo 的 HEAD 建立 tag <版本> 並推到 origin。
# 預設（with-release）同時在 FAKE_LOG_DIR 寫下這個 tag 的 Release 紀錄，需要先呼叫 use_fakes；
# 第二個引數是 no-release 時不寫（測試補建 Release 的情境）。
make_version_tag() {
  local release_mode="${2:-with-release}"
  case "$release_mode" in
    with-release | no-release) ;;
    *) fail "make_version_tag 的第二個引數只能是 with-release 或 no-release：$release_mode" ;;
  esac
  repo_git tag "$1" || fail "無法建立 tag：$1"
  repo_git push -q origin "$1" || fail "無法推送 tag：$1"
  if [ "$release_mode" = "with-release" ]; then
    write_release_record "$1"
  fi
}

# 以下由 test-release.sh 與 test-kotlin-release.sh 共用

# ---------------------------------------------------------------------------
# 環境變數與模式
# ---------------------------------------------------------------------------

# set_var 用的「沒有設定」：run-tests.sh 在每個測試開始前已經清掉相關變數，這個值表示維持沒有設定
NOT_SET="<not set>"

# set_var <名稱> <值>：值是 NOT_SET 時 unset 這個變數，否則 export（空字串也是一個值）
set_var() {
  if [ "$2" = "$NOT_SET" ]; then
    unset "$1"
  else
    export "$1=$2"
  fi
}

# set_fallback_variables <FALLBACK_PROVIDER> <FALLBACK_MODEL>：依序設定兩個 fallback 的變數
set_fallback_variables() {
  set_var LKAI_RELEASE_FALLBACK_PROVIDER "$1"
  set_var LKAI_RELEASE_FALLBACK_MODEL "$2"
}

# set_federation_variables：release workflow 換發 Anthropic 的 access token 用的四個變數（都是假值）
set_federation_variables() {
  export ANTHROPIC_FEDERATION_RULE_ID="$TEST_FEDERATION_RULE_ID"
  export ANTHROPIC_ORGANIZATION_ID="$TEST_ORGANIZATION_ID"
  export ACTIONS_ID_TOKEN_REQUEST_URL="https://oidc.example.invalid/token?api-version=2.0"
  export ACTIONS_ID_TOKEN_REQUEST_TOKEN="$TEST_OIDC_REQUEST_TOKEN"
}

# use_github_actions：在 GitHub Actions 中執行，換發要用的變數都有值
use_github_actions() {
  export GITHUB_ACTIONS=true
  set_federation_variables
}

# release_mode：正式發版
release_mode() {
  use_github_actions
  export LKAI_RELEASE_DRY_RUN=false
}

# use_step_summary：建立 GITHUB_STEP_SUMMARY 指向的暫存檔（先放一行「已有的內容」，附加時不能蓋掉它）
use_step_summary() {
  SUMMARY_FILE="$TEST_TMP/step-summary.md"
  printf '已有的內容\n' >"$SUMMARY_FILE"
  export GITHUB_STEP_SUMMARY="$SUMMARY_FILE"
}

# ---------------------------------------------------------------------------
# 檔案中的行
# ---------------------------------------------------------------------------

# assert_has_line <檔案> <完整的一行> [<說明>]：檔案裡有一行逐字等於它
assert_has_line() {
  if ! grep -x -F -q -- "$2" "$1" 2>/dev/null; then
    fail "${3:-檔案裡沒有這一行}：$2" "檔案（cat -v）：$(show_file "$1")"
  fi
}

# assert_lacks_line <檔案> <完整的一行> [<說明>]：檔案裡沒有逐字等於它的一行
assert_lacks_line() {
  if grep -x -F -q -- "$2" "$1" 2>/dev/null; then
    fail "${3:-檔案裡不該有這一行}：$2" "檔案（cat -v）：$(show_file "$1")"
  fi
}

# assert_files_equal <預期的檔案> <實際的檔案> <說明>：兩個檔案逐 byte 相同
assert_files_equal() {
  if ! cmp -s "$1" "$2"; then
    fail "$3" "預期（cat -v）：$(show_file "$1")" "實際（cat -v）：$(show_file "$2")"
  fi
}

# line_number <檔案> <完整的一行>：這一行第一次出現的行號；沒有這一行時什麼都不印
line_number() {
  grep -n -x -F -- "$2" "$1" 2>/dev/null | head -n 1 | cut -d: -f1
}

# assert_line_before <檔案> <行 a> <行 b>：兩行都在檔案裡，而且 a 在 b 之前
assert_line_before() {
  local a_number b_number
  a_number="$(line_number "$1" "$2")"
  b_number="$(line_number "$1" "$3")"
  if [ -z "$a_number" ] || [ -z "$b_number" ] || [ "$a_number" -ge "$b_number" ]; then
    fail "要先有「$2」，再有「$3」" "「$2」的行號：${a_number:-沒有}" "「$3」的行號：${b_number:-沒有}" \
      "檔案（cat -v）：$(show_file "$1")"
  fi
}

# assert_line_count <檔案> <完整的一行> <預期的次數>：這一行在檔案裡出現幾次
assert_line_count() {
  local count
  count="$(grep -c -x -F -- "$2" "$1" 2>/dev/null)"
  assert_equals "$3" "$count" "「$2」出現的次數"
}

# assert_wrapped_in_stop_commands <檔案> <被保護的那一行>：檔案裡有一行 ::stop-commands::<token>，
# token 是至少 32 個十六進位字元，之後有一行 ::<token>::，而被保護的那一行在這兩行之間（同一個檔案，也就是同一個流）
assert_wrapped_in_stop_commands() {
  local file="$1" text="$2" start_number token end_number text_number
  start_number="$(grep -n '^::stop-commands::' "$file" | head -n 1 | cut -d: -f1)"
  if [ -z "$start_number" ]; then
    fail "沒有 ::stop-commands::<token> 那一行" "檔案（cat -v）：$(show_file "$file")"
  fi
  token="$(sed -n "${start_number}p" "$file" | sed 's/^::stop-commands:://')"
  if ! printf '%s\n' "$token" | grep -q -E '^[0-9a-fA-F]{32,}$'; then
    fail "token 要是至少 32 個十六進位字元" "token（cat -v）：$(printf '%s' "$token" | cat -v)"
  fi
  end_number="$(line_number "$file" "::${token}::")"
  text_number="$(line_number "$file" "$text")"
  if [ -z "$end_number" ]; then
    fail "沒有對應的 ::<token>:: 那一行" "token：${token}" "檔案（cat -v）：$(show_file "$file")"
  fi
  if [ -z "$text_number" ]; then
    fail "沒有被保護的那一行：$text" "檔案（cat -v）：$(show_file "$file")"
  fi
  if [ "$start_number" -ge "$text_number" ] || [ "$text_number" -ge "$end_number" ]; then
    fail "「${text}」要在 ::stop-commands::<token> 與 ::<token>:: 之間" \
      "::stop-commands:: 的行號：${start_number}" "「${text}」的行號：${text_number}" "::<token>:: 的行號：${end_number}" \
      "檔案（cat -v）：$(show_file "$file")"
  fi
}

# assert_has_no_credential <檔案> <憑證的值>：檔案存在而且不含這個值（例如 API 金鑰）。
# 檔案不存在也失敗（不能因為讀不到而算通過）；失敗訊息只寫檔案名稱，不印出憑證的值
assert_has_no_credential() {
  if [ ! -f "$1" ]; then
    fail "檔案不存在，無法檢查有沒有憑證：$1"
  fi
  if grep -F -q -- "$2" "$1"; then
    fail "檔案含有憑證：$1"
  fi
}

# assert_plan <計畫> <上一版的那一行的值> <新版號>：報告的計畫、上一版與新版號三行。
# 上一版沒有時寫「（無）」。
assert_plan() {
  assert_has_line "$TEST_STDOUT" "計畫：$1"
  assert_has_line "$TEST_STDOUT" "上一版：$2"
  assert_has_line "$TEST_STDOUT" "新版號：$3"
}

# ---------------------------------------------------------------------------
# 假指令的紀錄
# ---------------------------------------------------------------------------

# call_count <假指令的記錄行>：calls.log 裡逐字等於這一行的行數；沒有 calls.log 時是 0
call_count() {
  if [ ! -f "$FAKE_LOG_DIR/calls.log" ]; then
    echo 0
    return
  fi
  grep -c -x -F -- "$1" "$FAKE_LOG_DIR/calls.log"
}

# lkai_request_count：送出幾次 AI 請求（升級等級加 Release Notes）
lkai_request_count() {
  echo $(($(call_count "lkai bump-level") + $(call_count "lkai release-notes")))
}

# assert_no_lkai_request：一次 AI 請求都沒有送
assert_no_lkai_request() {
  assert_equals "0" "$(lkai_request_count)" "不該送出任何 AI 請求"
}

# assert_no_release_created：假的 gh 沒有收到 release create
assert_no_release_created() {
  local count=0
  if [ -f "$FAKE_LOG_DIR/calls.log" ]; then
    count="$(grep -c '^gh release-create' "$FAKE_LOG_DIR/calls.log")"
  fi
  assert_equals "0" "$count" "不該建立任何 Release"
}

# arg_after <引數檔> <旗標>：假指令記錄的引數檔（一行一個引數）裡，跟在這個旗標後面的那一個引數
arg_after() {
  awk -v flag="$2" 'previous == flag { print; exit } { previous = $0 }' "$1"
}

# args_after_flag <引數檔> <旗標> <行數>：引數檔（一行一個引數）裡，旗標後面的幾行，以 | 接起來。
# 引數裡有 LF 時，一個引數會佔多行，所以要看幾行
args_after_flag() {
  local number
  number="$(line_number "$1" "$2")"
  if [ -z "$number" ]; then
    fail "引數檔裡沒有 $2：$1" "檔案（cat -v）：$(show_file "$1")"
  fi
  sed -n "$((number + 1)),$((number + $3))p" "$1" | paste -s -d '|' -
}

# assert_calls_in_order <記錄行>...：calls.log 依序出現這些行（中間可以有別的呼叫）
assert_calls_in_order() {
  local previous_line=0 expected offset
  for expected in "$@"; do
    offset="$(tail -n +$((previous_line + 1)) "$FAKE_LOG_DIR/calls.log" | grep -n -x -F -m 1 -- "$expected" | cut -d: -f1)"
    if [ -z "$offset" ]; then
      fail "calls.log 沒有依序出現「${expected}」（要在第 ${previous_line} 行之後）" "calls.log（cat -v）：$(show_file "$FAKE_LOG_DIR/calls.log")"
    fi
    previous_line=$((previous_line + offset))
  done
}

# args_without_provider_and_model <引數檔>：引數檔（一行一個引數）去掉 --provider 與 --model 後面各一行（值）之後的內容，
# 旗標本身留著。同一個請求以主要供應商與以 fallback 各送一次時，只有這兩個值不同，其餘要相同
args_without_provider_and_model() {
  awk '{ if (skip) { skip = 0; next } print; if ($0 == "--provider" || $0 == "--model") { skip = 1 } }' "$1"
}

# assert_retried_with_the_fallback <種類>：<種類>（bump-level 或 release-notes）的請求剛好送了兩次（沒有第三次）：
# 第一次是 anthropic / claude-opus-5-5，第二次是 openai / gpt-6-luna；除了這兩個值，兩次的引數相同
# （--prompt-file 是同一個檔、--timeout 180，Release Notes 另有 --max-output-tokens 8192），兩次收到的 prompt 也相同
assert_retried_with_the_fallback() {
  local first_args="$FAKE_LOG_DIR/lkai-$1-1.args" second_args="$FAKE_LOG_DIR/lkai-$1-2.args"
  assert_equals "2" "$(call_count "lkai $1")" "$1 的請求要送兩次，不多也不少"
  if [ -e "$FAKE_LOG_DIR/lkai-$1-3.args" ]; then
    fail "$1 的請求不該有第三次"
  fi
  assert_equals "anthropic" "$(args_after_flag "$first_args" "--provider" 1)" "第一次的 --provider"
  assert_equals "claude-opus-5-5" "$(args_after_flag "$first_args" "--model" 1)" "第一次的 --model"
  assert_equals "openai" "$(args_after_flag "$second_args" "--provider" 1)" "第二次的 --provider"
  assert_equals "gpt-6-luna" "$(args_after_flag "$second_args" "--model" 1)" "第二次的 --model"
  assert_equals "$(args_without_provider_and_model "$first_args")" "$(args_without_provider_and_model "$second_args")" \
    "除了 --provider 與 --model 的值，兩次的引數要相同"
  assert_files_equal "$FAKE_LOG_DIR/lkai-$1-1.prompt" "$FAKE_LOG_DIR/lkai-$1-2.prompt" "兩次收到的 prompt 要相同"
  assert_has_line "$second_args" "--prompt-file" "第二次要帶 --prompt-file（沒有這一行，上面的比較沒有意義）"
  assert_equals "180" "$(args_after_flag "$second_args" "--timeout" 1)" "第二次的 --timeout"
  if [ "$1" = "release-notes" ]; then
    assert_equals "8192" "$(args_after_flag "$second_args" "--max-output-tokens" 1)" "第二次的 --max-output-tokens"
  else
    assert_lacks_line "$second_args" "--max-output-tokens" "升級等級用預設的輸出上限"
  fi
}

# ---------------------------------------------------------------------------
# 暫存 repo 與 origin 的狀態
# ---------------------------------------------------------------------------

# 版號 commit 的 author（與 committer）：名稱|信箱
# shellcheck disable=SC2034  # 由測試檔使用
BOT_IDENTITY="github-actions[bot]|41898282+github-actions[bot]@users.noreply.github.com"

# remote_git <git 的引數>...：對 origin（bare repo）執行 git
remote_git() {
  git -C "$TEST_REMOTE" "$@"
}

# remote_tag_commit <tag>：remote 的 tag 指向的 commit；沒有這個 tag 時什麼都不印
remote_tag_commit() {
  remote_git rev-parse --verify --quiet "refs/tags/$1^{commit}"
}

# snapshot_repo_state：記下暫存 repo 與 origin 目前的狀態，assert_repo_untouched 拿來比對
snapshot_repo_state() {
  repo_git rev-parse HEAD >"$TEST_TMP/state-head.txt"
  git ls-remote "$TEST_REMOTE" >"$TEST_TMP/state-remote.txt"
  repo_git tag --list >"$TEST_TMP/state-tags.txt"
}

# assert_repo_untouched：和 snapshot_repo_state 當時相比，HEAD、origin 的 main 與 tag、本機的 tag 都沒有改變，
# 工作目錄是乾淨的（版號檔沒有被修改）
assert_repo_untouched() {
  repo_git rev-parse HEAD >"$TEST_TMP/after-head.txt"
  git ls-remote "$TEST_REMOTE" >"$TEST_TMP/after-remote.txt"
  repo_git tag --list >"$TEST_TMP/after-tags.txt"
  assert_files_equal "$TEST_TMP/state-head.txt" "$TEST_TMP/after-head.txt" "HEAD 被改變了"
  assert_files_equal "$TEST_TMP/state-remote.txt" "$TEST_TMP/after-remote.txt" "origin 的 main 或 tag 被改變了"
  assert_files_equal "$TEST_TMP/state-tags.txt" "$TEST_TMP/after-tags.txt" "本機的 tag 被改變了"
  assert_equals "" "$(repo_git status --porcelain)" "工作目錄要是乾淨的"
}

# ---------------------------------------------------------------------------
# workflow 與 script 中會發版的檔案清單
# ---------------------------------------------------------------------------

# has_glob_character <文字>：文字含有 * ? + [ ] ! 其中一個字元時回傳 0。
# 這些字元在 GitHub 的 paths 與 git 的 :(glob) pathspec 中語意不同或沒有查證（見 docs/releasing.md 5.2），
# 含有它們的 pattern 不能照抄到 release.sh。
has_glob_character() {
  case "$1" in
    *'*'* | *'?'* | *'+'* | *'['* | *']'* | *'!'*) return 0 ;;
  esac
  return 1
}

# is_plain_path <文字>：不是空字串、不以 / 開頭或結尾、不含 //、沒有 . 或 .. 的路徑片段時回傳 0。
# 以 / 結尾的路徑 git 當成整個資料夾，./README.md 這類寫法 git 會正規化，GitHub 的 pattern 卻要比對完整的路徑，
# 兩邊的結果不同（見 docs/releasing.md 5.2）。
is_plain_path() {
  case "$1" in
    '' | /* | */ | *//*) return 1 ;;
  esac
  case "/$1/" in
    */./* | */../*) return 1 ;;
  esac
  return 0
}

# read_workflow_release_patterns <workflow 檔案> <輸出檔> [<repo 根目錄>]：讀出 workflow 的 paths，每一條
# pattern 在輸出檔寫一行，順序和 workflow 相同。
# - 起點：整行只有 paths:（前面只有空白）的那一行，必須剛好一行；寫成同一行的清單（paths: [...]）
#   找不到這一行，讀取失敗。
# - 區塊：起點之後，到第一個縮排不比起點深、而且不是註解的非空白行為止。YAML 的註解可以是任何縮排，不會結束
#   清單，所以找結尾時略過註解行；區塊結尾的空白行與註解行（例如下一個 key 上方的說明）略過。
# - 區塊內其餘每一行都必須是 - '<pattern>'：任何縮排的註解、空行、雙引號或沒有引號的寫法都讓讀取失敗，
#   不會只讀到前面幾條而默默少檢查。
# - pattern 的形狀：檔案的完整路徑（is_plain_path，而且不含 * ? + [ ] !），或以 /** 結尾、前段是這樣的路徑；
#   其他形狀讓讀取失敗。
# - 有給 repo 根目錄時，檔案路徑的 pattern 在根目錄中是資料夾的話讀取失敗：資料夾要寫成 <資料夾>/**。
# - 一條都讀不到時失敗。
# 失敗時以 fail 結束，所以要直接在測試函式中呼叫，不放在 $(...) 或管線中（見 helpers.sh 開頭）；
# 迴圈只用 bash 的內建指令，以 < 重導檔案餵入。
read_workflow_release_patterns() {
  local workflow="$1" output="$2" root="${3:-}"
  local header_re='^[[:space:]]*paths:[[:space:]]*$'
  local item_re="^[[:space:]]*- '([^']+)'[[:space:]]*$"
  local header_count line leading indent header_indent=-1 pattern prefix
  local pending_line="" pending_number=0 line_number=0 count=0

  header_count="$(grep -c -E "$header_re" "$workflow" 2>/dev/null)"
  if [ "$header_count" != "1" ]; then
    fail "找不到剛好一行整行只有 paths: 的行：$workflow" \
      "符合的行數：${header_count:-0}" \
      "paths 要寫成區塊形式的清單，每一條一行 - '<pattern>'，測試才讀得到每一條"
  fi

  : >"$output" || fail "無法寫入：$output"
  while IFS= read -r line || [ -n "$line" ]; do
    line_number=$((line_number + 1))
    leading="${line%%[![:space:]]*}"
    if [ "$header_indent" -lt 0 ]; then
      if [[ $line =~ $header_re ]]; then
        header_indent=${#leading}
      fi
      continue
    fi
    # 空白行與註解行先記下來：之後還有清單的項目時，它們在清單中間，讀取失敗；之後是區塊的結尾時略過
    case "$line" in
      "$leading" | "$leading#"*)
        if [ "$pending_number" -eq 0 ]; then
          pending_line="$line"
          pending_number=$line_number
        fi
        continue
        ;;
    esac
    indent=${#leading}
    if [ "$indent" -le "$header_indent" ]; then
      break
    fi
    if [ "$pending_number" -ne 0 ]; then
      fail "paths 的清單中間有空行或註解（第 ${pending_number} 行），清單中不放註解與空行，說明寫在檔案開頭" \
        "那一行：$pending_line"
    fi
    if [[ ! $line =~ $item_re ]]; then
      fail "paths 的清單中有認不得的行（第 ${line_number} 行），每一條都要寫成 - '<pattern>'" \
        "那一行：$line"
    fi
    pattern="${BASH_REMATCH[1]}"
    prefix="${pattern%'/**'}"
    if has_glob_character "$prefix" || ! is_plain_path "$prefix"; then
      fail "paths 有這個測試認不得形狀的 pattern：$pattern" \
        "只有兩種形狀可以照抄到 release.sh 的 release_relevant_patterns：檔案的完整路徑（不以 / 開頭或結尾，不含 // 與 . 或 .. 的路徑片段，也不含 * ? + [ ] !），以及 <資料夾>/**（前段是這樣的路徑）；資料夾要寫成 <資料夾>/**" \
        "其他形狀要先確認 GitHub 與 git 的語意、換算 release.sh 的寫法，再擴充這個測試（見 docs/releasing.md 5.2）"
    fi
    if [ -n "$root" ] && [ "$prefix" = "$pattern" ] && [ -d "$root/$pattern" ]; then
      fail "paths 的 ${pattern} 在 repo 中是資料夾，要寫成 ${pattern}/**" \
        "git 把資料夾名稱當成整個資料夾，GitHub 的 pattern 只比對名稱相同的檔案，兩邊的結果不同（見 docs/releasing.md 5.2）"
    fi
    printf '%s\n' "$pattern" >>"$output" || fail "無法寫入：$output"
    count=$((count + 1))
  done <"$workflow"

  if [ "$count" -eq 0 ]; then
    fail "paths 底下讀不到任何一條 pattern：$workflow" \
      "清單的項目要比 paths: 縮排更深，每一條一行 - '<pattern>'；項目和 paths: 同一層縮排時也讀不到"
  fi
}

# read_script_release_patterns <release.sh> <輸出檔>：讀出 release.sh 的 release_relevant_patterns，每一條 pattern 在
# 輸出檔寫一行，順序和 script 相同。陣列必須寫成一行一條的 '<pattern>'，中間不放註解與空行；找不到剛好一個陣列、
# 有認不得的行，或一條都讀不到時失敗。和 read_workflow_release_patterns 一樣要直接在測試函式中呼叫。
read_script_release_patterns() {
  local script="$1" output="$2"
  local item_re="^  '([^']+)'$"
  local header_count line inside="" count=0

  header_count="$(grep -c -x -F 'release_relevant_patterns=(' "$script" 2>/dev/null)"
  if [ "$header_count" != "1" ]; then
    fail "找不到剛好一行 release_relevant_patterns=( ：$script" "符合的行數：${header_count:-0}"
  fi
  : >"$output" || fail "無法寫入：$output"
  while IFS= read -r line || [ -n "$line" ]; do
    if [ -z "$inside" ]; then
      if [ "$line" = 'release_relevant_patterns=(' ]; then
        inside="true"
      fi
      continue
    fi
    if [ "$line" = ')' ]; then
      break
    fi
    if [[ ! $line =~ $item_re ]]; then
      fail "release_relevant_patterns 中有認不得的行，每一條都要寫成兩個空格加 '<pattern>'" "那一行：$line"
    fi
    printf '%s\n' "${BASH_REMATCH[1]}" >>"$output" || fail "無法寫入：$output"
    count=$((count + 1))
  done <"$script"
  if [ "$count" -eq 0 ]; then
    fail "release_relevant_patterns 讀不到任何一條 pattern：$script"
  fi
}

# ---------------------------------------------------------------------------
# GITHUB_OUTPUT
# ---------------------------------------------------------------------------

# use_github_output：建立 GITHUB_OUTPUT 指向的暫存檔
use_github_output() {
  OUTPUT_FILE="$TEST_TMP/github-output.txt"
  : >"$OUTPUT_FILE"
  export GITHUB_OUTPUT="$OUTPUT_FILE"
}

# read_github_output <檔案> <名稱>：照 GitHub Actions 的規則讀出一個輸出的值，不加結尾的 LF；沒有這個名稱時回傳 1。
# 規則：一行裡先出現 = 時是「<名稱>=<值>」；先出現 << 時是「<名稱><<<分隔字串>」，值是之後到逐字等於分隔字串的
# 那一行之前的所有行；兩者都沒有的非空行是格式錯誤，回傳 2。同一個名稱出現兩次時以後面的為準
read_github_output() {
  local line name delimiter value found="" result="" before_equals before_heredoc
  while IFS= read -r line || [ -n "$line" ]; do
    [ -n "$line" ] || continue
    before_equals="${line%%=*}"
    before_heredoc="${line%%<<*}"
    if [ "$before_equals" != "$line" ] && [ "${#before_equals}" -lt "${#before_heredoc}" ]; then
      name="$before_equals"
      value="${line#*=}"
    elif [ "$before_heredoc" != "$line" ]; then
      name="$before_heredoc"
      delimiter="${line#*<<}"
      value=""
      while IFS= read -r line && [ "$line" != "$delimiter" ]; do
        value="${value}${value:+$'\n'}${line}"
      done
      [ "$line" = "$delimiter" ] || return 2
    else
      return 2
    fi
    if [ "$name" = "$2" ]; then
      found="true"
      result="$value"
    fi
  done <"$1"
  [ -n "$found" ] || return 1
  printf '%s' "$result"
}

# assert_output <名稱> <預期的值>：GITHUB_OUTPUT 的檔案中，這個輸出的值
assert_output() {
  local value status=0
  value="$(read_github_output "$OUTPUT_FILE" "$1")" || status=$?
  if [ "$status" -ne 0 ]; then
    fail "GITHUB_OUTPUT 讀不出 $1" "檔案（cat -v）：$(show_file "$OUTPUT_FILE")"
  fi
  assert_equals "$2" "$value" "輸出 $1 的值"
}

# ---------------------------------------------------------------------------
# 換發 Anthropic 的 access token
# ---------------------------------------------------------------------------

# assert_exchange_count <次數>：取得 GitHub 的 token 與換發各剛好這麼多次
assert_exchange_count() {
  assert_equals "$1" "$(call_count "curl github-oidc")" "取得 GitHub 的 OIDC token 的次數"
  assert_equals "$1" "$(call_count "curl anthropic-token")" "換發 access token 的次數"
}

# assert_no_token_leaked：stdout、stderr、job summary（有設定時）、job 的輸出（有設定時）與假指令的每個記錄
# （引數、prompt、Release）都沒有請求用的 token、GitHub 的 token 與 access token。::add-mask:: 的行除外，只准在 stderr
assert_no_token_leaked() {
  local part file
  grep -v '^::add-mask::' "$TEST_STDERR" >"$TEST_TMP/stderr-without-masks.txt"
  for part in "$TEST_OIDC_REQUEST_TOKEN" "$TEST_OIDC_TOKEN_PART" "$TEST_ACCESS_TOKEN_PART"; do
    assert_has_no_credential "$TEST_STDOUT" "$part"
    assert_has_no_credential "$TEST_TMP/stderr-without-masks.txt" "$part"
    for file in "${SUMMARY_FILE:-}" "${OUTPUT_FILE:-}"; do
      if [ -n "$file" ]; then
        assert_has_no_credential "$file" "$part"
      fi
    done
    while IFS= read -r file; do
      assert_has_no_credential "$file" "$part"
    done < <(find "$FAKE_LOG_DIR" -type f)
  done
}
