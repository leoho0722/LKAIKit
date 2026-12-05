#!/usr/bin/env bash
# test-run-tests.sh：run-tests.sh 的清除規則的測試（release-automation「Release script test isolation」
# 的「Clear the provider credentials before each test」）。
# 由 run-tests.sh 載入，不單獨執行。
#
# run-tests.sh 在每個測試函式開始前呼叫 clear_test_environment，清掉供應商的憑證變數。
# 這裡的測試函式確認：函式開始時，LKAI_OPENAI_API_KEY 與 LKAI_CODEX_ACCESS_TOKEN 都沒有設定。
# CI 沒有設定這兩個變數，所以這個測試在 CI 一定通過；要在設定了這兩個變數的 shell 執行，才看得出
# 清除規則有沒有作用，例如：
#   LKAI_OPENAI_API_KEY=stale-value LKAI_CODEX_ACCESS_TOKEN=stale-value \
#     bash .github/scripts/release/tests/run-tests.sh
#
# 斷言失敗的說明只寫出變數的名稱，不印出變數的值。
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。

# spectra-scenario: release-automation / Clear the provider credentials before each test
test_provider_credentials_are_not_set_inside_a_test_function() {
  local name
  for name in LKAI_OPENAI_API_KEY LKAI_CODEX_ACCESS_TOKEN; do
    if [ -n "${!name+x}" ]; then
      fail "${name} 在測試函式裡還有設定：run-tests.sh 的 clear_test_environment 要在每個測試開始前清掉它"
    fi
  done
}
