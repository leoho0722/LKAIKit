## Problem

PR #14（`add-codex-provider`）的 high 審查找到四個問題，owner 決定在合併前全部修正：

1. Codex 在串流中以 `error` 事件或 `response.failed` 回報 `usage_not_included`（方案不含 Codex）時，`lkai` 回報的是說明含代碼的無法辨識的串流錯誤，而同一個代碼出現在 HTTP 錯誤回應時是額度用完，兩條路徑的結果不同。
2. Codex 的錯誤回應中 `detail` 不是字串、而是 FastAPI 驗證錯誤的清單（例如 422 `{"detail":[{"loc":["body","input"],"msg":"Field required"}]}`）時，錯誤訊息整個遺失，只剩沒有訊息的無效請求。
3. access token 只剩幾秒到幾分鐘時會通過 `lkai` 的到期檢查；請求送到時已過期，服務回 401，使用者只看到沒有訊息的金鑰無效，看不到到期時間與更新方式。
4. 以 `--provider codex` 執行而沒有給憑證時，錯誤訊息寫「沒有可用的 API 金鑰」，沒有說要放的是 Codex `auth.json` 的 access token，使用者可能誤以為要去申請 OpenAI 的 API 金鑰。

## Root Cause

1. `add-codex-provider` 的決策「串流中的錯誤沿用 OpenAI 的規則」不替 Codex 處理任何串流代碼，理由是 `usage_not_included` 沒有實際觸發過。2026-12-05 查證 `openai/codex` 的原始碼：`codex-rs/codex-api/src/error.rs` 的 `parse_terminal_provider_error` 把串流終止錯誤中 `code` 為 `usage_not_included` 的對應成 `ApiError::UsageNotIncluded`，`codex-rs/codex-api/src/sse/responses_error_tests.rs` 也以 `error` 事件與 `response.failed` 測試這個代碼，所以它會出現在串流中。`LKOpenAIStreamState` 只認得 OpenAI 的額度代碼。
2. `LKOpenAICodexErrorBody` 把 `detail` 宣告成 `String`，型別不符時整個解碼失敗。
3. `LKAIChatProvider.validateCredential(_:now:)` 只拒絕 `expiration <= now`，沒有預留請求送達與時鐘誤差的時間。
4. `LKAIChatInputError.missingAPIKey(environmentName:)` 對每家供應商共用同一則訊息。

## Proposed Solution

1. `LKOpenAIStreamState` 新增和供應商無關的參數「額外的額度用完代碼」，預設為空集合，`LKOpenAIClient` 的行為不變；`LKOpenAICodexClient.makeEventMapper()` 傳入 `usage_not_included`，串流中的這個代碼成為額度用完，和 HTTP 路徑一致。
2. `LKOpenAICodexErrorBody` 接受字串或清單形式的 `detail`：清單中每一項的 `loc` 以 `.` 串接，接 `: ` 與 `msg`，各項以 `; ` 串接；不放每一項的 `input`，因為它可能回顯請求內容。
3. 到期檢查預留 5 分鐘：`expiration` 不晚於目前時間加 5 分鐘就拒絕；訊息改寫成「已經過了或距離現在不到 5 分鐘」。
4. `--provider codex` 沒有憑證時改報新的輸入錯誤 `missingCodexAccessToken`，訊息寫出 Codex 的 access token、`tokens.access_token` 與 `LKAI_CODEX_ACCESS_TOKEN`；選哪個錯誤由 `LKAIChatProvider` 的窮舉 `switch` 決定，不在其他地方比對供應商。

四項都從原因處修正，沒有只壓下症狀的部分。

## Success Criteria

- `swift test --filter LKOpenAICodexClientErrorTests`：串流中 `usage_not_included` 的 `error` 事件與 `response.failed` 都以額度用完結束。
- `LKAIOpenAITests` 中 `LKOpenAIClient` 的既有測試不改斷言、全部通過：參數的預設值是空集合，OpenAI 的行為不變。
- `swift test --filter LKOpenAICodexClientErrorTests`：清單形式的 `detail` 成為帶 `body.input: Field required` 這類訊息的無效請求；清單項目沒有 `msg` 時落回預設分類。
- `swift test --filter LKAIChatProviderTests`：到期時間在 `now` 之後 299 秒與剛好 300 秒的 token 被拒絕，301 秒的通過。
- `swift test --filter LKAIChatInputTests` 與 `LKAICommandProcessTests`：`--provider codex` 沒有憑證時，退出碼 64，標準錯誤第一行含 `LKAI_CODEX_ACCESS_TOKEN` 與 `tokens.access_token`。
- 清掉所有憑證變數的完整 `swift test` 通過、0 個警告；`spectra validate` 通過。

## Impact

- Affected specs: `codex-provider`、`cli-chat`
- Affected code:
  - Modified:
    - `Sources/LKAIOpenAI/LKOpenAIStreamState.swift`
    - `Sources/LKAIOpenAI/LKOpenAICodexClient.swift`
    - `Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift`
    - `Sources/LKAIKitCLI/LKAIChatProvider.swift`
    - `Sources/LKAIKitCLI/LKAIChatInput.swift`
    - `Sources/LKAIKitCLI/LKAIChatInputError.swift`
    - `Sources/LKAIKitCLI/LKAICLIText.swift`
    - `Sources/LKAIKitCLI/Resources/Localizable.xcstrings`
    - `Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift`
    - `Tests/LKAIKitCLITests/LKAIChatProviderTests.swift`
    - `Tests/LKAIKitCLITests/LKAIChatInputTests.swift`
    - `Tests/LKAIKitCLITests/LKAICommandProcessTests.swift`
    - `docs/adding-a-provider.md`
    - `README.md`、`AGENTS.md`（到期檢查的 5 分鐘緩衝）
  - New: none
  - Removed: none
