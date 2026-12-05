## Why

使用者要在私有 repo 的 CI 中，用自己 ChatGPT 方案的 Codex 額度執行 `lkai`，不必另外準備 OpenAI API 金鑰；`lkai` 目前只接受三家的 API 金鑰。2026-12-05 以使用者的 Codex 登入實測：`auth.json` 裡的 access token 可以直接呼叫 Codex 的 Responses 端點，請求與串流格式和 `LKOpenAIClient` 使用的 OpenAI Responses API 幾乎相同，所以可以沿用既有的實作。

## What Changes

- `LKAIOpenAI` 新增 `LKOpenAICodexClient`，以 `package` 存取層級宣告，只有同一個 package 的 `lkai` 用得到，App 看不到：
  - 以 Codex CLI `auth.json` 中 `tokens.access_token` 的值授權，送出 `POST https://chatgpt.com/backend-api/codex/responses`。
  - 請求內容沿用 `LKOpenAIResponsesRequestBody`，`store` 固定為 `false`；串流事件沿用 `LKOpenAIStreamState`。
  - HTTP 錯誤在 OpenAI 的規則之外，多處理 Codex 只有 `detail` 的錯誤格式，以及方案用量用完的 `usage_limit_reached`、`usage_not_included`。
- `LKAIOpenAI` 新增 `LKOpenAICodexAccessToken`，從 access token（JWT）讀出到期時間與 `chatgpt_account_id`；client 讀得到帳號 ID 時帶 `chatgpt-account-id` 標頭。
- `lkai` 新增 `--provider codex`：
  - 憑證來自 `--apiKey` 或環境變數 `LKAI_CODEX_ACCESS_TOKEN`，值是 access token。
  - access token 已經過期時，在送出請求前以輸入錯誤拒絕（退出碼 64），訊息寫出到期時間與更新的方式。
  - 說明加上一句：codex 的值是 Codex `auth.json` 的 `tokens.access_token`。
- `lkai` 不更新 token：不讀 refresh token，也不寫任何檔案；token 過期後由使用者重新放入。
- `lkai` 的行程測試移除環境變數的規則，從「以 `LKAI_` 開頭、以 `_API_KEY` 結尾」改成「每家供應商讀取憑證的環境變數」，因為 `LKAI_CODEX_ACCESS_TOKEN` 不符合原本的樣式。
- 另外兩條依同一個樣式運作的規則也補上 `LKAI_CODEX_ACCESS_TOKEN`：
  - CI 的單元測試：CI job 不定義它，讀它的實際 API 測試在 CI 顯示為略過。`ci.yml` 本來就沒有定義任何憑證，不用改。
  - 發版 script 的測試：`run-tests.sh` 每個測試開始前也清掉它，新增一個測試確認兩種變數都被清掉；`run-tests.sh` 與 `ci.yml` 描述清除規則的註解跟著改。
- 「401、402、403、429 以外的 4xx 帶訊息」的規則在 OpenAI、Gemini 各有一份，Codex 會是第三份；依 `docs/adding-a-provider.md` 第 7 章，收成 `LKAIError` 的 `package` 函式 `defaultInvalidRequest(httpStatusCode:message:)`：預設分類把狀態碼歸為無效請求時，回報帶供應商訊息的無效請求。三家都改呼叫它，行為不變；openai-provider 與 gemini-provider spec 的這一句改成「預設分類歸為無效請求的狀態碼」，之後修改預設分類時三家一起跟著改。
- 文件：`docs/adding-a-provider.md` 的對照表加上 Codex 一欄並記下規則的例外；`docs/releasing.md` 註明本 repo 的發版不使用 codex；`README.md` 與 `AGENTS.md` 加上 codex。

## Capabilities

### New Capabilities

- `codex-provider`: `LKOpenAICodexClient` 如何以 ChatGPT 的 access token 對 Codex 的 Responses 端點完成 chat-client 的約定：送出的請求、帳號 ID 標頭、串流事件、結束原因、用量與錯誤的對應、token 的遮蔽，以及 App 用不到它。

### Modified Capabilities

- `cli-chat`: `--provider` 的值與環境變數兩張表加上 `codex`；輸入檢查新增「Codex access token 已過期」一條；說明寫出 codex 的值是 access token。
- `continuous-integration`: 「Unit tests without real API keys」在 `LKAI_*_API_KEY` 之外明列 `LKAI_CODEX_ACCESS_TOKEN`：CI job 不定義它，讀它的測試顯示為略過。
- `release-automation`: 「Release script test isolation」每個測試前清掉的變數加上 `LKAI_CODEX_ACCESS_TOKEN`，並新增「每個測試前清掉供應商憑證」的情境；和發版流程有關的規則不變。
- `openai-provider`: 「Error mapping」中帶 `error.message` 的無效請求，狀態碼條件從列出 401、402、403、429 改成「chat-client 的預設分類歸為無效請求」；行為不變。
- `gemini-provider`: 「Error mapping」中 Interactions 格式帶 `error.message` 的無效請求，狀態碼條件同樣改成依預設分類；行為不變。

## Impact

- 新增：`Sources/LKAIOpenAI/LKOpenAICodexClient.swift`、`Sources/LKAIOpenAI/LKOpenAICodexAccessToken.swift`、`Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift`，以及 `Tests/LKAIOpenAITests/` 中 Codex 的測試檔。
- 修改：`Sources/LKAICore/Networking/LKAIAPIKey.swift`（只改註解：可以讀原始值的用途補上第四種，讀出憑證內含、本身不是密鑰的資訊）、`Sources/LKAICore/Chat/LKAIError.swift`（新增 `package` 函式 `defaultInvalidRequest(httpStatusCode:message:)`）、`Sources/LKAIOpenAI/LKOpenAIErrorBody.swift`、`Sources/LKAIOpenAI/LKOpenAIClient.swift`、`Sources/LKAIGemini/LKGeminiErrorBody.swift` 與 `Sources/LKAIGemini/LKGeminiClient.swift`（4xx 帶訊息的判斷改呼叫它，說明跟著改）、`Tests/LKAICoreTests/Chat/LKAIErrorTests.swift`、`Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift`（請求內容的編碼移進來，兩個 client 共用）、`Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift` 與 `Sources/LKAIOpenAI/LKOpenAIStreamState.swift`（只改註解：與 Codex 共用，修改前見 `docs/adding-a-provider.md`；`LKOpenAIResponsesRequestBody.swift` 與 `LKOpenAIErrorBody.swift` 也加同一行）、`Sources/LKAITestSupport/LKAIMockHTTPClient.swift`（新增 `replaying(_:)`）與 `Tests/LKAITestSupportTests/LKAIMockHTTPClientTests.swift`、`Tests/LKAIAnthropicTests/LKAnthropicClientTestSupport.swift`、`Tests/LKAIOpenAITests/LKOpenAIClientTestSupport.swift` 與 `Tests/LKAIGeminiTests/LKGeminiClientTestSupport.swift`（改呼叫 `replaying(_:)`）、`Tests/LKAIOpenAITests/LKAIServerSentEvent+OpenAIEvents.swift`、`Sources/LKAIKitCLI/LKAIChatProvider.swift`、`Sources/LKAIKitCLI/LKAIChatInput.swift`、`Sources/LKAIKitCLI/LKAIChatInputError.swift`、`Sources/LKAIKitCLI/LKAICLIText.swift`、`Sources/LKAIKitCLI/Resources/Localizable.xcstrings`，以及 `Tests/LKAIKitCLITests/` 中逐家列出供應商的測試與 `LKAICommandTestSupport.swift`；`.github/scripts/release/tests/run-tests.sh`（清除變數的規則與註解）；`.github/workflows/ci.yml`（只改「執行發版 script 的測試」step 上方的註解）。
- 新增測試：`.github/scripts/release/tests/test-run-tests.sh`。
- 文件：`docs/adding-a-provider.md`、`docs/releasing.md`、`README.md`、`AGENTS.md`。
- 不變：`LKAICore` 的公開 API 與共同流程（只改 `LKAIAPIKey.swift` 的註解，並在 `LKAIError` 新增一個 `package` 函式）、OpenAI 與 Gemini 的錯誤分類結果、chat-client spec、`LKAIKit` 的公開 API、`Package.swift`、`.github/workflows/release.yml`、發版 script（`.github/scripts/release/` 中 `tests/` 以外的檔案）、`ci.yml` 的 step 與設定、setup action（`action.yml`）。
- 外部依賴：Codex 的 `backend-api` 沒有公開文件，OpenAI 可能不經通知修改或封鎖第三方的呼叫；風險與退路寫在 design。
