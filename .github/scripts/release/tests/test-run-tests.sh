#!/usr/bin/env bash
# test-run-tests.sh：run-tests.sh 的清除規則的測試（release-automation「Release script test isolation」
# 的「Clear the provider credentials before each test」）。
# 由 run-tests.sh 載入，不單獨執行。
#
# run-tests.sh 在每個測試函式開始前呼叫 clear_test_environment，清掉供應商的憑證變數。
# test_provider_credentials_are_not_set_inside_a_test_function 確認：函式開始時，
# LKAI_OPENAI_API_KEY 與 LKAI_CODEX_ACCESS_TOKEN 都沒有設定。CI 沒有設定這兩個變數，所以它在 CI
# 一定通過；要在設定了這兩個變數的 shell 執行，才看得出清除規則有沒有作用，例如：
#   LKAI_OPENAI_API_KEY=stale-value LKAI_CODEX_ACCESS_TOKEN=stale-value \
#     bash .github/scripts/release/tests/run-tests.sh
#
# 另一個測試 test_clear_test_environment_unsets_provider_credentials 自己在函式內設定這兩個變數，
# 再呼叫 clear_test_environment，所以不必在設定了變數的 shell 執行，在 CI 也看得出清除規則有沒有作用。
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

# 和上面的測試不同：這個測試自己建立前提（在函式內 export 這兩個變數，再呼叫 clear_test_environment），
# 不依賴執行 run-tests.sh 的 shell 有沒有設定它們，所以在 CI 也看得出清除規則有沒有作用。
# spectra-scenario: release-automation / Clear the provider credentials before each test
test_clear_test_environment_unsets_provider_credentials() {
  local name
  export LKAI_OPENAI_API_KEY=stale-value LKAI_CODEX_ACCESS_TOKEN=stale-value
  clear_test_environment
  for name in LKAI_OPENAI_API_KEY LKAI_CODEX_ACCESS_TOKEN; do
    if [ -n "${!name+x}" ]; then
      fail "${name} 在呼叫 clear_test_environment 之後還有設定：clear_test_environment 沒有清掉它"
    fi
  done
}
