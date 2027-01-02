#!/usr/bin/env bash
# fake-common.sh：假的 lkai、gh、swift、gradlew、curl 共用的函式，由這些假指令載入，不單獨執行。
#
# - 假指令把「收到的引數」「收到的 prompt」與「Release 紀錄」寫在 FAKE_LOG_DIR，測試再去檢查。
# - FAKE_LOG_DIR 只記錄引數（lkai 另外記下引數個數）與 prompt 檔案，不記錄任何環境變數或憑證，
#   所以 script 若把憑證放進命令列引數，測試在 FAKE_LOG_DIR 裡找得到它，就看得出來。
# - 換發 Anthropic access token 的測試要看憑證有沒有交到對的地方，所以憑證另外記在 FAKE_LOG_DIR 以外的
#   FAKE_CREDENTIALS_DIR（都是測試用的假值）。
#
# FAKE_LOG_DIR 內的檔案：
#   calls.log                     每次呼叫一行，依先後排列：lkai bump-level、lkai release-notes、lkai -v、
#                                 gh release-list、gh release-create <tag>、gh workflow-run <檔名>、swift build、
#                                 swift show-bin-path、gradlew check、gradlew upload、curl（查詢 Maven Central）、
#                                 curl github-oidc（取得 GitHub 的 OIDC token）、curl anthropic-token（換發）
#   lkai-<種類>-<n>.args          第 n 次 lkai 請求的引數，一行一個；<種類> 是 bump-level 或 release-notes
#   lkai-<種類>-<n>.prompt        第 n 次請求收到的 prompt 檔案的複本
#   lkai-<種類>-<n>.argc          第 n 次請求的引數個數：引數檔一行一個，分不出「一個含 LF 的引數」與
#                                 「被拆成兩個引數」，要再比個數
#   gh-release-list-<n>.args、gh-release-create-<n>.args、gh-workflow-run-<n>.args、swift-build-<n>.args、
#   gradlew-<n>.args、curl-<n>.args  各指令的引數
#   gradlew-<n>.commit、gradlew-<n>.version  第 n 次執行 gradlew 時的 commit 與 gradle.properties 的版號
#   releases/<tag>/               這個 tag 的 Release 紀錄（gh release list 列出這些 tag）
#     title、notes                Release 的標題與內容
#
# FAKE_CREDENTIALS_DIR 內的檔案（沒有設定時不記錄）：
#   visible.log                   每次呼叫一行「<指令> <變數名稱>」：這個指令的環境中看得到的憑證變數，
#                                 只查 LKAI_ANTHROPIC_ACCESS_TOKEN 與 ACTIONS_ID_TOKEN_REQUEST_TOKEN
#   lkai-access-tokens.txt        每次 lkai 請求一行：「<供應商> <收到的 access token>」，沒有收到時寫 none
#   github-oidc-<n>.stdin、anthropic-token-<n>.stdin  curl 從 stdin 收到的內容
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。

# fake_require_log_dir <指令名稱>：FAKE_LOG_DIR 沒有設定或不存在時，印出訊息並以 70 結束
fake_require_log_dir() {
  if [ -z "${FAKE_LOG_DIR:-}" ] || [ ! -d "$FAKE_LOG_DIR" ]; then
    echo "測試用的 $1：FAKE_LOG_DIR 沒有設定或資料夾不存在（測試要先呼叫 use_fakes）" >&2
    exit 70
  fi
}

# fake_write_args_file <檔案> [<引數>...]：把引數一行一個寫進檔案
fake_write_args_file() {
  local file="$1" arg
  shift
  : >"$file"
  for arg in "$@"; do
    printf '%s\n' "$arg" >>"$file"
  done
}

# fake_next_index <前綴>：印出下一個還沒用過的序號（從 1 開始），依 FAKE_LOG_DIR 內的 <前綴>-<n>.args 計算
fake_next_index() {
  local n=1
  while [ -e "$FAKE_LOG_DIR/$1-$n.args" ]; do
    n=$((n + 1))
  done
  printf '%s\n' "$n"
}

# fake_log_call <文字>：在 calls.log 加一行
fake_log_call() {
  printf '%s\n' "$1" >>"$FAKE_LOG_DIR/calls.log"
}

# fake_log_visible_credentials <指令>：這個指令的環境中看得到哪些憑證變數，每個在 visible.log 加一行，只寫名稱
fake_log_visible_credentials() {
  local name
  if [ -z "${FAKE_CREDENTIALS_DIR:-}" ]; then
    return 0
  fi
  for name in LKAI_ANTHROPIC_ACCESS_TOKEN ACTIONS_ID_TOKEN_REQUEST_TOKEN; do
    if [ -n "${!name+x}" ]; then
      printf '%s %s\n' "$1" "$name" >>"$FAKE_CREDENTIALS_DIR/visible.log"
    fi
  done
}
