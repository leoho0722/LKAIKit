#!/usr/bin/env bash
# release-lib.sh：release.sh（Swift 版）與 kotlin-release.sh（Kotlin 版）共用的發版邏輯，由它們載入，不單獨執行。
#
# 放在這裡的是兩版相同的部分：狀態變數、結束時的收尾、訊息與報告、AI 文字的保護、版號的比較與版本 tag、
# 呼叫 lkai（含 fallback）、模式與供應商的解析、AI 回答的檢查、會發版的檔案的比對。產品不同的部分（版號檔、
# tag 的前綴、會發版的檔案清單、計畫、推送與發佈）留在各自的 script。changelog.sh 也載入它，只用其中的
# 訊息、版號格式與暫存資料夾。
#
# 載入的方式：
# - 呼叫端先設定 script_dir（這個檔案所在的資料夾）再載入，載入之後才設定 tag_prefix 與 release_relevant_patterns。
# - 載入時就裝上 EXIT、HUP、INT、TERM 的 trap，呼叫端不可以再裝自己的。
# - 函式以下面「狀態」的變數交換結果，不以 stdout 回傳：它們會呼叫 fail，放在 $(…) 裡時 fail 只結束那一層的
#   subshell。以 stdout 回傳的只有 printable、random_token、highest_ancestor_tag 與 lkai_request_description，它們不呼叫 fail。
#
# 報告：模式選定之後的每一個結束點（沒有可發佈的變更、dry run、發佈成功、失敗）都由 EXIT trap（finish）
# 印一次，而且只印一次；模式還沒選定就失敗時不印。fail、fail_with_ai_text 與 nothing-to-release 的分支只設定
# 狀態與退出碼。報告只產生一份資料：stdout 是每行「名稱：值」；GITHUB_STEP_SUMMARY 指定檔案時，
# 同一份附加進去，每行前面加「- 」成為 Markdown 的清單，Release Notes 原樣接在後面。退出碼是 0 時，
# 報告在各行之後依序接補建的 Release Notes（有補建時）與這次的 Release Notes（有的話）。
#
# fallback：每個 AI 請求（升級等級、Release Notes、Swift 版補建 Release 的 Release Notes）都經 ask_lkai，
# 都先以主要的供應商與模型送出。啟用 fallback 而且 lkai 以 0、2 以外的退出碼結束（沒有收到回答）時，ask_lkai 先照常寫出那一次的
# stderr，再寫一行警告，以同一個 prompt 檔與同樣的選項改用 fallback 重送一次；第二次的退出碼與 stdout 就是這個請求的
# 結果，不再嘗試別的組合。沒有收到回答包括 1（額度不足、速率限制、服務過載、逾時，以及拒答、請求被服務拒絕、金鑰無效）
# 與 64（例如金鑰沒有設定），所以警告不一定代表額度或服務的問題，原因看警告之前主要供應商的 stderr。
# 在 GitHub Actions 中換發 Anthropic 的 access token 失敗時（見下一段），lkai 還沒執行，直接失敗，不改用 fallback。
# 退出碼 2 是模型已經作答、但沒有正常結束，不重送；目前是輸出被截斷與超過上下文上限兩種（cli-chat 規定結束原因不是
# completed 都以 2 結束，LKAIFinishReason 增加 case 時範圍跟著變）。退出碼 0 但回答不合格、Release Notes 是空的，
# 是回答內容的問題，也不重送，照原來的規則失敗。
# dry run 與正式發版的做法相同，所有失敗都在寫入 remote 之前。
#
# Anthropic 的憑證：在 GitHub Actions 中不用 API 金鑰，以 Workload Identity Federation 換取短期的 access token
# （exchange_anthropic_access_token）。每次以 anthropic 執行 lkai 之前各換一次：access token 最長約 10 分鐘，GitHub 的
# OIDC token 只能換一次，各換一次就不必計算剩下的時間。換發失敗多半是設定錯誤，改用 fallback 會讓它沒有人發現，
# 所以直接失敗。token 只放在 shell 變數，以 stdin 交給 curl、以環境變數交給 lkai；先以 ::add-mask:: 登記遮蔽再使用。
# 本機執行（GITHUB_ACTIONS 不是 true）時不換發，由 lkai 自己讀金鑰。設定與失敗的處理見 docs/releasing.md 3.5 與 4.1。
#
# AI 的文字（被拒絕的回答、Release Notes、lkai 的 stderr：模型的拒答文字會出現在裡面）：
# GITHUB_ACTIONS 是 true 時，print_ai_text 在文字前後各寫一行 ::stop-commands::<token> 與 ::<token>::
# （和文字在同一個流），GitHub 就不會執行文字裡的 workflow command。job summary 不是 job log，不加標記。
#
# 兩版都讀的環境變數：
#   LKAI_RELEASE_DRY_RUN                 沒有設定、空字串或 true：dry run；false：正式發版，只在 GitHub Actions 中允許
#   LKAI_RELEASE_PROVIDER、LKAI_RELEASE_MODEL                本次的供應商與模型
#   LKAI_RELEASE_DEFAULT_PROVIDER、LKAI_RELEASE_DEFAULT_MODEL  repository 的預設值
#   LKAI_RELEASE_FALLBACK_PROVIDER、LKAI_RELEASE_FALLBACK_MODEL  主要供應商沒有回答時改用的供應商與模型，值原樣交給 lkai、
#                                        這個 script 不檢查，也沒有內建的預設值；兩個都設定才啟用，兩個都沒有設定
#                                        （或空字串）時不啟用，只設一個時失敗；和主要的供應商與模型完全相同時，
#                                        這次不使用 fallback（寫一行警告）
#   LKAI_RELEASE_REMOTE、LKAI_RELEASE_BRANCH                 推送的 remote 與 branch，預設 origin 與 main（測試以暫存的 remote 取代）
#   GITHUB_ACTIONS                       true 時訊息以 ::error:: 開頭
#   GH_TOKEN                             gh 讀取；這個 script 不讀、不印
#   GITHUB_STEP_SUMMARY                  報告附加到這個檔案
#   ANTHROPIC_FEDERATION_RULE_ID、ANTHROPIC_ORGANIZATION_ID  換發用的 federation rule 與組織的識別碼；在 GitHub Actions 中
#                                        用到 anthropic 時必須設定
#   ACTIONS_ID_TOKEN_REQUEST_URL、ACTIONS_ID_TOKEN_REQUEST_TOKEN  job 有 id-token: write 時由 GitHub 設定，用來取得 OIDC token；
#                                        載入時就取消匯出，其他指令看不到
#   API 金鑰（LKAI_*_API_KEY）與本機設定的 access token 由 lkai 自己讀取，這裡不讀、不印、不放進引數。
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。
#
# 錯誤處理的慣例：不用 set -e、set -u 或 pipefail。每個會失敗的指令都要接 || fail（或明確處理）：
# 只有 fail 才記得到失敗的步驟（current_step），報告才寫得出「失敗的步驟」。不經 fail 的非 0 結束
# （例如被訊號中止）由 finish 補上目前的步驟。

# shellcheck disable=SC2034,SC2154,SC2329
# SC2034：這裡設定、只有呼叫端使用的變數（bot_name、plan 等）；SC2154：script_dir 由呼叫端設定；
# SC2329：finish 由 EXIT 的 trap 呼叫，shellcheck 看不出 trap 裡的呼叫，會把 finish 與只被它呼叫的函式都當成沒用到

version_pattern='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
# 推送的 remote 與 branch；測試以暫存的 bare repo 取代
remote_name="${LKAI_RELEASE_REMOTE:-origin}"
branch_name="${LKAI_RELEASE_BRANCH:-main}"
# 版號 commit 的 author 與 committer。只以環境變數套用在 commit 那一個指令上，不修改 git 設定
bot_name="github-actions[bot]"
bot_email="41898282+github-actions[bot]@users.noreply.github.com"
# 去掉 AI 回答前後的字元：空格、Tab、CR、LF
answer_whitespace=$' \t\r\n'
# 被拒絕的回答最多印出幾個 bytes
answer_preview_bytes=200
# 版本 tag 的前綴：Swift 版沒有（tag 就是版號），Kotlin 版是 kmp-，由呼叫端在載入之後設定
tag_prefix=""
# 會發版的檔案，每一條以 :(glob)<pattern> 交給 git diff；由呼叫端在載入之後設定
release_relevant_patterns=()

# 寫法的提醒：變數後面緊接著中文或全形標點時一定要寫成 ${名稱}。macOS 的 bash 3.2 會把非 ASCII 的位元組
# 當成變數名稱的一部分，$provider，模型 會被當成另一個（沒有設定的）變數，訊息就缺了值而且變成亂碼。

# 換發 Anthropic 的 access token：端點、GitHub 的 OIDC token 的 audience（已經過 URL 編碼）與格式。
# token 與識別碼符合格式才使用：要放進標頭、JSON 與 ::add-mask:: 那一行，不能有引號或換行
anthropic_token_url="https://api.anthropic.com/v1/oauth/token"
anthropic_audience="https%3A%2F%2Fapi.anthropic.com"
federation_identifier_pattern='^[A-Za-z0-9_-]+$'
github_oidc_token_pattern='^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$'
access_token_pattern='^[A-Za-z0-9._~+/=-]+$'
# 換發被拒絕時，回應最多印出幾個字元
token_response_preview_length=500
# 能向 GitHub 取得 OIDC token 的兩個變數只有這個 script 使用：取消匯出，git、gh、swift 與 lkai 都看不到，不能自己再換
export -n ACTIONS_ID_TOKEN_REQUEST_URL ACTIONS_ID_TOKEN_REQUEST_TOKEN

# 狀態：報告與失敗時的訊息會用到。current_step 在每一步開始前設定，失敗時就是失敗的步驟
mode=""
provider=""
model=""
# fallback 的供應商與模型：兩個都不是空的才表示啟用 fallback；不啟用時（沒有設定，或和主要的相同）兩個都是空的
fallback_provider=""
fallback_model=""
plan=""
bump_level=""
previous_version=""
# 上一版是否已知：升版設定上一版時、照原樣發佈找上一版成功後才是 true。找上一版失敗時，上一版是未知的
# （不是「沒有上一版」），報告不印「上一版：」那一行
previous_version_known="false"
next_version=""
# 只有 Kotlin 版設定：計畫依據的 commit，與報告最後的一行說明（例如這次沒有發佈到的變更）
plan_commit=""
report_note=""
current_step=""
failed_step=""
# 版本 tag 的版號（名稱是 <tag_prefix><版號> 的 tag，去掉前綴，每行一個）與其中最高的一個，由 load_version_tags 設定。
# git tag --list 只在那裡執行一次，篩選也在那裡做；之後都讀這兩個值，不再篩選
version_tags=""
highest_tag_version=""
# find_version_tag_commit 找到的 commit；沒有那個 tag 時是空的
version_tag_commit=""
# list_release_relevant_changes 找到的檔案，每行一個；沒有時是空的
release_relevant_changes=""

# 報告：選定模式之後才印（report_enabled）。nothing_to_release 時，報告之後接一行說明。
# 補建的 Release（repaired_tag，dry run 時是「將會補建」的）與這次的 Release 都只在退出碼是 0 時
# 附上 Release Notes：先補建的（repair_notes_for_report），再這次的（release_notes_for_report）
report_enabled="false"
nothing_to_release="false"
repaired_tag=""
repair_notes_for_report=""
release_notes_for_report=""

# 正在收 lkai 的 stderr 的檔案：run_lkai_attempt 在 lkai 執行前記下，lkai 結束後、印出之前清空（主要供應商與 fallback 的
# 每一次嘗試都一樣）。lkai 執行途中收到訊號時，trap 要等 lkai 結束才執行，檔案已經寫完但還沒印出，
# 由 finish 補印，免得 AI 的文字遺失
pending_lkai_stderr=""

# fallback 的使用狀況，由 ask_lkai 記下：
# - fallback_steps：改用 fallback 重送的請求的步驟名稱（current_step），依發生順序以「、」串接，例如
#   「判斷升級等級、撰寫 Release Notes」；沒有請求改用 fallback 時是空的。報告據此印出「改用 fallback 的請求」
# - last_request_used_fallback：最近一次 ask_lkai 有沒有改用 fallback（每次呼叫開頭先清成 false）；
#   請求失敗時，呼叫端的錯誤訊息據此多寫 fallback 的供應商與模型
fallback_steps=""
last_request_used_fallback="false"

# 保護 AI 文字用的 token：GITHUB_ACTIONS 是 true 時，第一次需要時產生，之後重複使用
ai_text_token=""

# exchange_anthropic_access_token 換來的 access token；run_lkai_attempt 用完就清空
anthropic_access_token=""

# 暫存資料夾：放 prompt、lkai 的 stdout 與讀出的版號檔；結束時刪除
work_dir=""

# 清掉暫存資料夾。寫成函式，EXIT trap 在寫完報告之後呼叫它
cleanup() {
  if [ -n "$work_dir" ]; then
    rm -rf "$work_dir"
  fi
}

# 每個結束點都在這裡收尾：第一行就存下退出碼；模式選定之後印報告（只印一次）；再清暫存資料夾；
# 退出碼保持原樣。報告裡的 AI 文字寫不出來（產生不了 token）時，退出碼改成 1。
finish() {
  local exit_code=$?
  trap - EXIT
  # 報告與清理一定要做完，所以之後收到的 HUP、INT、TERM 都忽略：否則 trap 的 exit 1 會在 finish 的途中結束它
  # （例如 ::<token>:: 沒有印出來、暫存資料夾沒有清掉）。runner 真的要停止這個 script 時，還有 SIGKILL
  trap '' HUP INT TERM
  # 不經 fail 的非 0 結束（例如被訊號中止，trap 把它轉成 exit 1）沒有記下失敗的步驟：補上目前的步驟
  if [ "$exit_code" -ne 0 ] && [ -z "$failed_step" ]; then
    failed_step="$current_step"
  fi
  # 被訊號中止時，lkai 的 stderr 可能已經寫進檔案、還沒印出來：補印
  if [ -n "$pending_lkai_stderr" ] && [ -s "$pending_lkai_stderr" ]; then
    print_ai_text "$(cat "$pending_lkai_stderr")" >&2 || true
  fi
  if [ "$report_enabled" = "true" ]; then
    report_enabled="false"
    if ! emit_report "$exit_code" && [ "$exit_code" -eq 0 ]; then
      exit_code=1
    fi
  fi
  cleanup
  exit "$exit_code"
}
trap finish EXIT
trap 'exit 1' HUP INT TERM

# ---------------------------------------------------------------------------
# 訊息與報告
# ---------------------------------------------------------------------------

# printable <值>：把 LF 與 CR 換成可見的 <LF>、<CR> 再印出，免得訊息裡帶進去的值多出一行，
# 被當成另一條 workflow command
printable() {
  local value="$1" lf=$'\n' cr=$'\r'
  value="${value//$cr/<CR>}"
  value="${value//$lf/<LF>}"
  printf '%s' "$value"
}

# error_line <訊息>：把一行錯誤訊息寫到 stderr。GITHUB_ACTIONS 是 true 時以 ::error:: 開頭成為 annotation，
# 其他情況以 Error: （冒號後有一個空格）開頭
error_line() {
  local prefix="Error: "
  if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
    prefix="::error::"
  fi
  printf '%s%s\n' "$prefix" "$1" >&2
}

# warning_line <訊息>：把一行警告寫到 stderr，不影響退出碼。GITHUB_ACTIONS 是 true 時以 ::warning:: 開頭，
# 其他情況以 Warning: （冒號後有一個空格）開頭
warning_line() {
  local prefix="Warning: "
  if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
    prefix="::warning::"
  fi
  printf '%s%s\n' "$prefix" "$1" >&2
}

# random_token：從 /dev/urandom 取 16 個 byte，印出 32 個十六進位字元；取不到或長度不是 32 時什麼都不印、回傳 1
random_token() {
  local token
  token="$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')" || token=""
  if ! [[ "$token" =~ ^[0-9a-f]{32}$ ]]; then
    return 1
  fi
  printf '%s' "$token"
}

# ensure_ai_text_token：GITHUB_ACTIONS 是 true 時用的 token，一次執行只產生一次。產生失敗時回傳 1，
# print_ai_text 就不會印出 AI 的文字
ensure_ai_text_token() {
  local token
  if [ -n "$ai_text_token" ]; then
    return 0
  fi
  if ! token="$(random_token)"; then
    error_line "無法產生保護 AI 文字用的隨機 token，所以不印出 AI 的文字"
    return 1
  fi
  ai_text_token="$token"
}

# print_ai_text <文字>：印出 AI 的文字（被拒絕的回答、Release Notes）。AI 的文字一律經過這個函式寫出。
# GITHUB_ACTIONS 是 true 時，文字前後各寫一行 ::stop-commands::<token> 與 ::<token>::，和文字在同一個流
# （呼叫端把輸出導到 stdout 或 stderr，標記跟著走）；沒有 token 時什麼都不印，回傳 1
print_ai_text() {
  if [ "${GITHUB_ACTIONS:-}" != "true" ]; then
    printf '%s\n' "$1"
    return 0
  fi
  ensure_ai_text_token || return 1
  printf '::stop-commands::%s\n' "$ai_text_token"
  printf '%s\n' "$1"
  printf '::%s::\n' "$ai_text_token"
}

# write_report：向 stdout 印出報告，每行「名稱：值」，不知道的行不印
write_report() {
  printf '模式：%s\n' "$mode"
  if [ -n "$provider" ]; then
    printf '供應商：%s\n' "$(printable "$provider")"
  fi
  if [ -n "$model" ]; then
    printf '模型：%s\n' "$(printable "$model")"
  fi
  # fallback 的供應商與模型兩個都不是空的才印；改用 fallback 的請求依發生順序列出（沒有啟用時三行都不印）
  if [ -n "$fallback_provider" ] && [ -n "$fallback_model" ]; then
    printf 'fallback 供應商：%s\n' "$(printable "$fallback_provider")"
    printf 'fallback 模型：%s\n' "$(printable "$fallback_model")"
  fi
  if [ -n "$fallback_steps" ]; then
    printf '改用 fallback 的請求：%s\n' "$fallback_steps"
  fi
  if [ -n "$plan" ]; then
    printf '計畫：%s\n' "$plan"
  fi
  if [ -n "$bump_level" ]; then
    printf '升級等級：%s\n' "$bump_level"
  fi
  # 沒有可發佈的變更時，上一版與新版號都沒有值，不印；上一版未知時（找上一版失敗）也不印
  if [ "$previous_version_known" = "true" ]; then
    if [ -n "$previous_version" ]; then
      printf '上一版：%s\n' "$previous_version"
    else
      printf '上一版：（無）\n'
    fi
  fi
  if [ -n "$next_version" ]; then
    printf '新版號：%s\n' "$next_version"
  fi
  if [ -n "$plan_commit" ]; then
    printf '計畫的 commit：%s\n' "$plan_commit"
  fi
  if [ -n "$repaired_tag" ]; then
    printf '補建的 Release：%s\n' "$repaired_tag"
  fi
  if [ -n "$report_note" ]; then
    printf '備註：%s\n' "$report_note"
  fi
  if [ -n "$failed_step" ]; then
    printf '失敗的步驟：%s\n' "$failed_step"
  fi
  return 0
}

# write_summary <報告> <退出碼>：GITHUB_STEP_SUMMARY 指定檔案時，把同一份報告以 Markdown 附加進去：
# 每行前面加「- 」成為清單，沒有可發佈的變更時接一行說明；退出碼是 0 時，補建的 Release Notes 與這次的
# Release Notes 依序原樣接在後面（不加 stop-commands 的標記）。
# 寫入失敗（例如資料夾不存在）時只在 stderr 印一行警告，不改變退出碼
write_summary() {
  local report_text="$1" exit_code="$2" summary_text
  if [ -z "${GITHUB_STEP_SUMMARY:-}" ]; then
    return 0
  fi
  summary_text="$(printf '%s\n' "$report_text" | sed 's/^/- /')"
  if [ "$nothing_to_release" = "true" ]; then
    summary_text="${summary_text}"$'\n\n沒有可發佈的變更。'
  fi
  if [ "$exit_code" -eq 0 ] && [ -n "$repair_notes_for_report" ]; then
    summary_text="${summary_text}"$'\n\n補建的 Release Notes（'"${repaired_tag}"$'）：\n\n'"${repair_notes_for_report}"
  fi
  if [ "$exit_code" -eq 0 ] && [ -n "$release_notes_for_report" ]; then
    summary_text="${summary_text}"$'\n\nRelease Notes：\n\n'"${release_notes_for_report}"
  fi
  # 一個簡單指令一次寫完。2>/dev/null 放在 >> 之前，開檔失敗時 bash 自己的訊息才不會印出來；
  # 不用 { …; } 群組來導向：實測（macOS 的 bash 3.2.57）群組的重新導向失敗時，後面的警告印不出來，
  # 一個簡單指令的警告印得出來
  if ! printf '%s\n' "$summary_text" 2>/dev/null >>"$GITHUB_STEP_SUMMARY"; then
    warning_line "無法寫入 GITHUB_STEP_SUMMARY（$(printable "$GITHUB_STEP_SUMMARY")），job summary 沒有這次的報告"
  fi
  return 0
}

# emit_report <退出碼>：印出報告：stdout 是每行「名稱：值」，沒有可發佈的變更時接一行說明；退出碼是 0 時，
# 依序接「補建的 Release Notes（<tag>）：」與補建的文字（有補建時）、「Release Notes：」與這次的
# Release Notes（有的話），兩段 AI 的文字都經過 print_ai_text；再寫入 job summary。stdout 與 summary
# 用同一份報告資料。AI 的文字因為沒有 token 而印不出來時回傳 1。
emit_report() {
  local exit_code="$1" report_text status=0
  report_text="$(write_report)"
  printf '%s\n' "$report_text"
  if [ "$nothing_to_release" = "true" ]; then
    printf '沒有可發佈的變更。\n'
  fi
  if [ "$exit_code" -eq 0 ] && [ -n "$repair_notes_for_report" ]; then
    printf '補建的 Release Notes（%s）：\n' "$repaired_tag"
    print_ai_text "$repair_notes_for_report" || status=1
  fi
  if [ "$exit_code" -eq 0 ] && [ -n "$release_notes_for_report" ]; then
    printf 'Release Notes：\n'
    print_ai_text "$release_notes_for_report" || status=1
  fi
  write_summary "$report_text" "$exit_code"
  return "$status"
}

# fail_before_mode <訊息>：模式還沒選定時失敗：只寫錯誤訊息，沒有報告（spec 規定選定模式之後才有報告）
fail_before_mode() {
  error_line "$1"
  exit 1
}

# fail <訊息>：失敗：錯誤訊息寫到 stderr，記下失敗的步驟，以 1 結束；報告（含失敗的步驟）由 EXIT trap 印
fail() {
  error_line "$1"
  failed_step="$current_step"
  exit 1
}

# fail_with_ai_text <訊息> <AI 的文字>：同 fail，但先把 AI 的文字寫在錯誤訊息後面（同一個流，經過 print_ai_text）。
# 錯誤訊息那一行不含 AI 的文字；沒有 token 而印不出 AI 的文字時，那個 print_ai_text 已經寫了錯誤訊息
fail_with_ai_text() {
  error_line "$1"
  print_ai_text "$2" >&2 || true
  failed_step="$current_step"
  exit 1
}

# ---------------------------------------------------------------------------
# 版號的比較
# ---------------------------------------------------------------------------

# version_greater <版號 a> <版號 b>：a 比 b 大（逐段以整數比較）。兩個版號都要符合版號格式
version_greater() {
  local a_major a_minor a_patch b_major b_minor b_patch
  IFS=. read -r a_major a_minor a_patch <<<"$1"
  IFS=. read -r b_major b_minor b_patch <<<"$2"
  if [ "$((10#$a_major))" -ne "$((10#$b_major))" ]; then
    [ "$((10#$a_major))" -gt "$((10#$b_major))" ]
    return
  fi
  if [ "$((10#$a_minor))" -ne "$((10#$b_minor))" ]; then
    [ "$((10#$a_minor))" -gt "$((10#$b_minor))" ]
    return
  fi
  [ "$((10#$a_patch))" -gt "$((10#$b_patch))" ]
}

# load_version_tags：列出版本 tag，設定 version_tags 與 highest_tag_version。列不出來時失敗（不能當成沒有 tag）；
# 篩選後是空的不算失敗，只是沒有版本 tag
load_version_tags() {
  local all_tags tag version
  all_tags="$(git tag --list)" || fail "無法列出 git 的 tag（git tag --list 失敗）"
  version_tags=""
  highest_tag_version=""
  while IFS= read -r tag; do
    version="${tag#"$tag_prefix"}"
    if [ "$tag" != "${tag_prefix}${version}" ] || ! [[ "$version" =~ $version_pattern ]]; then
      continue
    fi
    version_tags="${version_tags}${version}"$'\n'
    if [ -z "$highest_tag_version" ] || version_greater "$version" "$highest_tag_version"; then
      highest_tag_version="$version"
    fi
  done <<<"$all_tags"
}

# fail_if_a_greater_tag_exists <目前的版號>：有比目前的版號更大的版本 tag 時失敗，訊息寫出最高的那一個
fail_if_a_greater_tag_exists() {
  if [ -n "$highest_tag_version" ] && version_greater "$highest_tag_version" "$1"; then
    fail "有比目前的版號 $1 更大的版本 tag：${tag_prefix}${highest_tag_version}（最高的 tag）"
  fi
}

# find_version_tag_commit <版號>：把這個版號的 tag 指向的 commit 放進 version_tag_commit；load_version_tags 沒有列出
# 這個 tag 時是空的。tag 存在但解析不成 commit（例如指向 tree）時失敗，不能當成沒有 tag 而照原樣發佈
find_version_tag_commit() {
  version_tag_commit=""
  if printf '%s\n' "$version_tags" | grep -q -x -F -- "$1"; then
    version_tag_commit="$(git rev-parse --verify --quiet "refs/tags/${tag_prefix}$1^{commit}")" ||
      fail "目前版號的 tag ${tag_prefix}$1 沒有指向 commit"
  fi
}

# list_release_relevant_changes <起點的 commit> <終點的 commit>：把兩個 commit 之間有改變、而且會發版的檔案
# （release_relevant_patterns）放進 release_relevant_changes。失敗時回傳非 0，由呼叫端 || fail
list_release_relevant_changes() {
  local pattern pathspecs
  pathspecs=()
  for pattern in "${release_relevant_patterns[@]}"; do
    pathspecs+=(":(glob)$pattern")
  done
  release_relevant_changes="$(git diff --name-only "$1" "$2" -- "${pathspecs[@]}")"
}

# highest_ancestor_tag <commit> [<版號>]：印出最高的版本 tag 的版號，它要是 <commit> 的祖先；有給 <版號> 時，
# 還要比 <版號> 小。沒有這樣的 tag 時什麼都不印。讀 load_version_tags 取得的 version_tags。
# 出錯時以 error_line 寫一行原因（原因本身成為 annotation）並回傳非 0：版本 tag 解析不成 commit
# （例如指向 tree），或 git merge-base 出錯（退出碼 1 才是「不是祖先」，其他非 0 都是出錯）。
# 這個函式在 $(…) 中呼叫，裡面不能用 fail（fail 的 exit 只會結束 subshell）；error_line 只印訊息、不 exit，
# 在 $(…) 中也安全。呼叫端接 || fail，寫簡短的結論
highest_ancestor_tag() {
  local commit="$1" below="${2:-}" candidate candidate_commit merge_status highest=""
  for candidate in $version_tags; do
    if [ -n "$below" ] && ! version_greater "$below" "$candidate"; then
      continue
    fi
    candidate_commit="$(git rev-parse --verify --quiet "refs/tags/${tag_prefix}$candidate^{commit}")" || {
      error_line "版本 tag $(printable "${tag_prefix}$candidate") 沒有指向 commit"
      return 1
    }
    merge_status=0
    git merge-base --is-ancestor "$candidate_commit" "$commit" || merge_status=$?
    if [ "$merge_status" -eq 1 ]; then
      continue
    fi
    if [ "$merge_status" -ne 0 ]; then
      error_line "無法判斷版本 tag $(printable "${tag_prefix}$candidate") 是不是祖先（git merge-base --is-ancestor 以 ${merge_status} 結束）"
      return "$merge_status"
    fi
    if [ -z "$highest" ] || version_greater "$candidate" "$highest"; then
      highest="$candidate"
    fi
  done
  printf '%s' "$highest"
}

# ---------------------------------------------------------------------------
# 換發 Anthropic 的 access token
# ---------------------------------------------------------------------------

# uses_token_exchange <供應商>：以這個供應商執行 lkai 之前要換發 access token
uses_token_exchange() {
  [ "${GITHUB_ACTIONS:-}" = "true" ] && [ "$1" = "anthropic" ]
}

# check_token_exchange_settings：換發要用的變數都有值、識別碼的格式正確，否則失敗；訊息只寫名稱，不含值
check_token_exchange_settings() {
  local name missing="" hint=""
  for name in ANTHROPIC_FEDERATION_RULE_ID ANTHROPIC_ORGANIZATION_ID \
    ACTIONS_ID_TOKEN_REQUEST_URL ACTIONS_ID_TOKEN_REQUEST_TOKEN; do
    if [ -n "${!name:-}" ]; then
      continue
    fi
    missing="${missing:+${missing}、}${name}"
    case "$name" in
      ACTIONS_*) hint="；ACTIONS_ID_TOKEN_REQUEST_* 由 GitHub 設定，沒有時檢查 job 的權限有沒有 id-token: write" ;;
    esac
  done
  if [ -n "$missing" ]; then
    fail "換發 Anthropic 的 access token 缺少環境變數：${missing}${hint}。設定方式見 docs/releasing.md 3.5"
  fi
  for name in ANTHROPIC_FEDERATION_RULE_ID ANTHROPIC_ORGANIZATION_ID; do
    if ! [[ "${!name}" =~ $federation_identifier_pattern ]]; then
      fail "${name} 的格式不對：只能有英文字母、數字、_ 與 -，檢查 secret 有沒有多貼空白、換行或引號"
    fi
  done
}

# mask_token <token>：登記遮蔽，之後的 log 由 GitHub 換成 ***。要先確認格式（沒有換行），而且不可以在 stop-commands 區塊內呼叫
mask_token() {
  printf '::add-mask::%s\n' "$1" >&2
}

# exchange_anthropic_access_token：取得 GitHub 的 OIDC token，換成 Anthropic 的 access token，放進 anthropic_access_token。
# 任何一步失敗都以 fail 結束。
# token 以 printf（shell 內建）接管線交給 curl：放在引數會留在程序清單，bash 3.2 的 here-string 會寫暫存檔。
# 取得 GitHub 的 token 可以重試；換發不重試，第一次可能已經用掉那個 token，再送一次一定被拒絕。
exchange_anthropic_access_token() {
  local response assertion status
  response="$(printf 'Authorization: Bearer %s\n' "$ACTIONS_ID_TOKEN_REQUEST_TOKEN" |
    curl --silent --show-error --fail --proto '=https' --retry 3 --max-time 30 --header @- \
      "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=${anthropic_audience}")" || response=""
  assertion="$(printf '%s' "$response" | jq -r '.value // empty' 2>/dev/null)"
  if ! [[ "$assertion" =~ $github_oidc_token_pattern ]]; then
    fail "無法取得 GitHub 的 OIDC token：確認 job 的權限有 id-token: write；權限沒有問題時多半是 GitHub 暫時故障，重新執行即可"
  fi
  mask_token "$assertion"

  # 值都檢查過格式，可以直接放進 JSON
  response="$(printf '{"grant_type":"urn:ietf:params:oauth:grant-type:jwt-bearer","assertion":"%s","federation_rule_id":"%s","organization_id":"%s"}' \
    "$assertion" "$ANTHROPIC_FEDERATION_RULE_ID" "$ANTHROPIC_ORGANIZATION_ID" |
    curl --silent --show-error --proto '=https' --max-time 60 --header 'content-type: application/json' \
      --data-binary @- --write-out '\n%{http_code}' "$anthropic_token_url")" ||
    fail "無法連上 Anthropic 換發 access token（curl 失敗，原因見上面）；main 與 tag 都沒有改變，重新執行即可"
  status="${response##*$'\n'}"
  response="${response%$'\n'*}"
  case "$status" in
    200) ;;
    401)
      fail "Anthropic 拒絕換發 access token（401）。回應不寫原因，要到 Claude Console 的 authentication history 查（https://platform.claude.com/keys/workload-identity?tab=history）；那裡沒有這次的紀錄時，檢查 ANTHROPIC_FEDERATION_RULE_ID 與 ANTHROPIC_ORGANIZATION_ID"
      ;;
    *)
      response="${response//"$assertion"/[REDACTED]}"
      fail_with_ai_text "換發 Anthropic 的 access token 失敗（狀態碼 $(printable "$status")），回應：" \
        "${response:0:$token_response_preview_length}"
      ;;
  esac
  anthropic_access_token="$(printf '%s' "$response" | jq -r '.access_token // empty' 2>/dev/null)"
  if ! [[ "$anthropic_access_token" =~ $access_token_pattern ]]; then
    anthropic_access_token=""
    fail "換發 Anthropic 的 access token 的回應沒有可用的 access_token"
  fi
  mask_token "$anthropic_access_token"
}

# ---------------------------------------------------------------------------
# 呼叫 lkai
# ---------------------------------------------------------------------------

# run_lkai_attempt <供應商> <模型> <prompt 檔> <輸出檔> <stderr 檔> [<額外的 lkai 選項>...]：以指定的供應商與模型
# 送出 lkai 一次，stdout 寫到輸出檔（已經有內容時蓋掉）。不加 --stream 與 --apiKey，憑證由 lkai 從環境變數讀。
# 在 GitHub Actions 中以 anthropic 送出時，先換發 access token（失敗時整個 script 結束），只在這一次 lkai 執行的期間匯出。
# 回傳 lkai 的退出碼（非 0 就是這一次嘗試失敗）。
# lkai 的 stderr 先收進 stderr 檔，lkai 結束之後，不論成功或失敗，有內容時以 print_ai_text 寫到這個 script 的
# stderr：模型拒答時，lkai 把模型寫的拒答文字印在 stderr（Details: …），可能含有 workflow command，
# 所以要和其他 AI 的文字一樣包起來。
# 以重新導向收 stderr，不用 pipe 或 process substitution：lkai 仍是這個 script 的直接子行程，
# 被訊號中止時，trap 會等它結束才執行；pending_lkai_stderr 在 lkai 執行前設定，這個 stderr 檔印出之前才清空，
# 被訊號中止時由 finish 補印。
run_lkai_attempt() {
  local request_provider="$1" request_model="$2" prompt_file="$3" output_file="$4" stderr_file="$5" status=0
  shift 5
  if uses_token_exchange "$request_provider"; then
    exchange_anthropic_access_token
    export LKAI_ANTHROPIC_ACCESS_TOKEN="$anthropic_access_token"
  fi
  pending_lkai_stderr="$stderr_file"
  lkai --provider "$request_provider" --model "$request_model" --prompt-file "$prompt_file" --timeout 180 "$@" \
    >"$output_file" 2>"$stderr_file" || status=$?
  if uses_token_exchange "$request_provider"; then
    unset LKAI_ANTHROPIC_ACCESS_TOKEN
    anthropic_access_token=""
  fi
  pending_lkai_stderr=""
  if [ -s "$stderr_file" ]; then
    # 印不出來（產生不了 token）時，print_ai_text 已經寫了錯誤訊息；原本的結果照常回傳
    print_ai_text "$(cat "$stderr_file")" >&2 || true
  fi
  return "$status"
}

# ask_lkai <prompt 檔> <輸出檔> [<額外的 lkai 選項>...]：送出一個請求，先以選定的供應商與模型，stdout 寫到輸出檔。
# 回傳最後一次嘗試的退出碼（非 0 就是失敗）；lkai 的 stderr 與其他細節見 run_lkai_attempt。
# 啟用 fallback，而且主要的供應商與模型以 0、2 以外的退出碼結束（沒有收到回答）時，在它的 stderr 之後寫一行警告
# （步驟、主要的供應商與模型、退出碼、fallback 的供應商與模型；值經 printable），再以同一個 prompt 檔與同樣的選項
# 改用 fallback 重送一次：stderr 收進 <輸出檔>.fallback.err（主要的收進 <輸出檔>.err），stdout 蓋掉同一個輸出檔，
# 它的退出碼與 stdout 就是這個請求的結果，不再嘗試別的組合。警告是這個 script 自己寫的一行，
# 不放進 print_ai_text 的 stop-commands 區塊（否則 GitHub 不會把它當成警告）。
# 退出碼 0（成功）與 2（模型已經作答，目前是輸出被截斷或超過上下文上限）不重送；拒答、請求被服務拒絕、金鑰無效是 1，
# 會重送。沒有啟用 fallback 時行為和沒有這個功能時相同。
# 呼叫端只看退出碼；失敗時用 lkai_request_description 寫出這個請求用過的組合。
ask_lkai() {
  local prompt_file="$1" output_file="$2" status=0
  shift 2
  last_request_used_fallback="false"
  run_lkai_attempt "$provider" "$model" "$prompt_file" "$output_file" "${output_file}.err" "$@" || status=$?
  if [ "$status" -eq 0 ] || [ "$status" -eq 2 ] || [ -z "$fallback_provider" ] || [ -z "$fallback_model" ]; then
    return "$status"
  fi
  warning_line "${current_step}：主要供應商 $(printable "$provider") / $(printable "$model") 失敗（退出碼 ${status}），改用 fallback $(printable "$fallback_provider") / $(printable "$fallback_model") 重送"
  last_request_used_fallback="true"
  fallback_steps="${fallback_steps:+${fallback_steps}、}${current_step}"
  status=0
  run_lkai_attempt "$fallback_provider" "$fallback_model" "$prompt_file" "$output_file" "${output_file}.fallback.err" "$@" || status=$?
  return "$status"
}

# lkai_request_description：寫在失敗訊息裡，描述最近一次 ask_lkai 用過的組合：「供應商 <p>，模型 <m>」；
# 那一次改用過 fallback（也就是兩次都失敗）時，再接「；fallback 供應商 <fp>，模型 <fm> 也失敗」。
# 值都經 printable。沒有重送時的文字，和沒有 fallback 這個功能時的失敗訊息相同
lkai_request_description() {
  printf '供應商 %s，模型 %s' "$(printable "$provider")" "$(printable "$model")"
  if [ "$last_request_used_fallback" = "true" ]; then
    printf '；fallback 供應商 %s，模型 %s 也失敗' "$(printable "$fallback_provider")" "$(printable "$fallback_model")"
  fi
}

# ---------------------------------------------------------------------------
# 模式、供應商與模型
# ---------------------------------------------------------------------------

# select_mode：依 LKAI_RELEASE_DRY_RUN 設定 mode。要在讀版號與送出任何 AI 請求之前呼叫；模式選定之前失敗時沒有報告
select_mode() {
  local dry_run_value="${LKAI_RELEASE_DRY_RUN-}"
  case "$dry_run_value" in
    "" | true)
      mode="dry-run"
      ;;
    false)
      if [ "${GITHUB_ACTIONS:-}" != "true" ]; then
        fail_before_mode "LKAI_RELEASE_DRY_RUN 是 false 時要正式發版，但正式發版只能在 GitHub Actions 中執行"
      fi
      mode="release"
      ;;
    *)
      fail_before_mode "LKAI_RELEASE_DRY_RUN 的值不認得：$(printable "$dry_run_value")；只能是 true、false，或沒有設定、空字串"
      ;;
  esac

  # 模式選定了：之後的每個結束點都印報告
  report_enabled="true"
}

# resolve_provider_and_model：設定 provider、model 與 fallback 的兩個變數。要在第一次 ask_lkai 之前呼叫
resolve_provider_and_model() {
  # 供應商：本次的值 → repository 的預設值 → anthropic
  provider="${LKAI_RELEASE_PROVIDER:-}"
  if [ -z "$provider" ]; then
    provider="${LKAI_RELEASE_DEFAULT_PROVIDER:-}"
  fi
  if [ -z "$provider" ]; then
    provider="anthropic"
  fi

  # 模型：本次指定了供應商時，只看本次的模型；否則本次的模型 → repository 的預設模型 →
  # 兩個預設值都沒有設定時用 claude-opus-5-5。供應商與模型的值都原樣交給 lkai，這裡不檢查。
  if [ -n "${LKAI_RELEASE_PROVIDER:-}" ]; then
    model="${LKAI_RELEASE_MODEL:-}"
  else
    model="${LKAI_RELEASE_MODEL:-}"
    if [ -z "$model" ]; then
      model="${LKAI_RELEASE_DEFAULT_MODEL:-}"
    fi
    if [ -z "$model" ] && [ -z "${LKAI_RELEASE_DEFAULT_PROVIDER:-}" ]; then
      model="claude-opus-5-5"
    fi
  fi
  if [ -z "$model" ]; then
    fail "沒有可用的模型：請設定 LKAI_RELEASE_MODEL 或 LKAI_RELEASE_DEFAULT_MODEL"
  fi

  # fallback：兩個變數都是空字串或沒有設定時不啟用，和沒有 fallback 時完全相同。只設了其中一個是設定錯誤，
  # 在送出任何 AI 請求之前失敗（訊息只寫變數的名稱，不含值）。兩個都有值時，值原樣保留，這裡不檢查；
  # 但和主要的供應商與模型完全相同時，重送同一組沒有意義，這次不啟用 fallback，只寫一行警告（值經 printable，
  # 免得值裡的 CR、LF 讓警告多出一行）
  local requested_fallback_provider="${LKAI_RELEASE_FALLBACK_PROVIDER:-}"
  local requested_fallback_model="${LKAI_RELEASE_FALLBACK_MODEL:-}"
  if [ -n "$requested_fallback_provider" ] || [ -n "$requested_fallback_model" ]; then
    if [ -z "$requested_fallback_provider" ] || [ -z "$requested_fallback_model" ]; then
      fail "fallback 的設定不完整：LKAI_RELEASE_FALLBACK_PROVIDER 與 LKAI_RELEASE_FALLBACK_MODEL 要兩個都設定，或兩個都不設定"
    fi
    if [ "$requested_fallback_provider" = "$provider" ] && [ "$requested_fallback_model" = "$model" ]; then
      warning_line "fallback 的供應商與模型和主要的相同（$(printable "$provider") / $(printable "$model")），這次不使用 fallback"
    else
      fallback_provider="$requested_fallback_provider"
      fallback_model="$requested_fallback_model"
    fi
  fi

  # 主要或 fallback 會用到 Anthropic 時，換發要用的設定在送出任何請求之前就檢查
  if uses_token_exchange "$provider" || uses_token_exchange "$fallback_provider"; then
    check_token_exchange_settings
  fi
}

# create_work_dir：建立暫存資料夾，結束時由 finish 刪除
create_work_dir() {
  work_dir="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/lkai-release.XXXXXX")" ||
    fail "無法建立暫存資料夾"
}

# ---------------------------------------------------------------------------
# AI 的回答
# ---------------------------------------------------------------------------

# ask_bump_level <prompt 檔> <輸出檔>：請 AI 判斷升級等級，把接受的回答放進 bump_level。
# 回答是 lkai 的 stdout 去掉前後的空格、Tab、CR、LF，剛好是 major、minor、patch 才接受，其他都失敗
ask_bump_level() {
  local answer answer_preview
  ask_lkai "$1" "$2" ||
    fail "lkai 的升級等級請求失敗（$(lkai_request_description)）"

  answer="$(cat "$2")"
  answer="${answer#"${answer%%[!"$answer_whitespace"]*}"}"
  answer="${answer%"${answer##*[!"$answer_whitespace"]}"}"
  case "$answer" in
    major | minor | patch)
      bump_level="$answer"
      ;;
    *)
      # 被拒絕的回答只印前 200 bytes：截在字元中間時，iconv -c 去掉不完整的字元；
      # 結尾不完整時 iconv 的退出碼是 1，還會在 stderr 印一行訊息，所以要吞掉
      answer_preview="$(printf '%s' "$answer" | head -c "$answer_preview_bytes" | iconv -c -f UTF-8 -t UTF-8 2>/dev/null || true)"
      fail_with_ai_text "AI 回答的升級等級不是 major、minor 或 patch，回答的前 $answer_preview_bytes bytes 如下：" "$answer_preview"
      ;;
  esac
}

# ask_release_notes <prompt 檔> <輸出檔> [<訊息裡的用途>]：請 AI 撰寫 Release Notes，寫到輸出檔；空白的回答失敗。
# 用途寫在失敗訊息的「Release Notes」前面，例如「補建用的 」（結尾的空格也要給）
ask_release_notes() {
  local purpose="${3:-}"
  ask_lkai "$1" "$2" --max-output-tokens 8192 ||
    fail "lkai 的${purpose:- }Release Notes 請求失敗（$(lkai_request_description)）"
  case "$(cat "$2")" in
    *[![:space:]]*) ;;
    *) fail "${purpose}Release Notes 是空的：lkai 的回答只有空白" ;;
  esac
}

# ---------------------------------------------------------------------------
# GitHub Release
# ---------------------------------------------------------------------------

# has_release <tag>：最近 100 個 Release 中有這個 tag 時回傳 0，沒有時回傳 1；列不出來時失敗。
# 只看最近 100 個：目前版號是那一版最高的 tag，它的 Release 存在時一定是最近建立的那幾個之一
# （兩版的 Release 合計，限制見 docs/releasing.md）
has_release() {
  local release_tags
  release_tags="$(gh release list --limit 100 --json tagName --jq '.[].tagName')" ||
    fail "無法列出最近的 Release（gh release list 失敗）"
  printf '%s\n' "$release_tags" | grep -q -x -F -- "$1"
}
