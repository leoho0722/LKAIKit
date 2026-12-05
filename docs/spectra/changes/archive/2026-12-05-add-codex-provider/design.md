## Context

使用者要在私有 repo 的 CI 中，以自己 ChatGPT 方案的 Codex 額度執行 `lkai`（見 proposal）。依 `docs/adding-a-provider.md` 第 2 章，開始前已讀完該清單，下面逐項記錄。

**使用者的決定**（2026-12-05，本 change 規劃時）：

- 以 Codex CLI 的 `auth.json` 授權，不走 OpenAI 的「Sign in with ChatGPT」路線。
- 只開放給 `lkai` 在 CI 使用，iOS/macOS App 不開放。
- `lkai` 只讀 access token、不更新 token：不碰 refresh token，不寫回任何檔案。
- client 放在 `LKAIOpenAI`，以 `package` 存取層級宣告，沿用 OpenAI Responses 的 mapper。
- 本 repo 的 `release.yml` 不接 Codex：Codex 的 CI 文件寫明 ChatGPT 登入不要用在公開或開源的 repo，LKAIKit 是公開 repo。給私有 repo 透過 setup action 使用。
- CI 的 secret 只放 access token（`tokens.access_token`），不放整份 `auth.json`；`--provider` 的值是 `codex`，環境變數是 `LKAI_CODEX_ACCESS_TOKEN`。

**查證方式**（2026-12-05，主對話）：

- 官方文件：`developers.openai.com/codex/auth.md`（轉址到 `learn.chatgpt.com/docs/auth.md`）與 `learn.chatgpt.com/docs/auth/ci-cd-auth.md`；另讀「Sign in with ChatGPT」的開發者文件與 Help Center，只用來確認 OpenAI 給第三方的官方路線，本 change 不採用。官方文件沒有寫 `backend-api` 的請求格式。
- 原始碼：`openai/codex` 的 `main`，commit `e6944d0`（2026-12-05），讀 `codex-rs/` 的 auth、請求、SSE 與錯誤處理。
- 本機 Codex CLI 0.172.0 的 `~/.codex/auth.json`：只讀欄位名稱與 JWT 的時間欄位，沒有印出任何 token。
- 實際請求：以使用者的 access token 對 `https://chatgpt.com/backend-api/codex` 送出 17 次（`GET /models` 3 次、`POST /responses` 14 次），模型 `gpt-6-luna`，Plus 方案；token 放在 shell 變數、以 process substitution 交給 curl，輸出檔確認沒有 token 後才保留，含 session cookie 的回應標頭已刪除。用量依回應的 `usage` 合計約 17,000 個輸入 token（其中 16,816 來自 4 次快取測試）、不到 100 個輸出 token；這是加總回報值的估計，沒有對方案後台核對。方案用量的回應標頭 `x-codex-primary-used-percent` 在測試期間都是 0。

**對照表第 4 章的 Codex 一欄**（標「實測」的是本次的實際請求，標「原始碼」的只依 `openai/codex`，標「文件」的只依官方文件）：

| 項目 | 結果 |
| --- | --- |
| `auth.json` | 欄位為 `OPENAI_API_KEY`（ChatGPT 登入時是 null）、`tokens`（`id_token`、`access_token`、`refresh_token`、`account_id`）、`last_refresh`（實測）；新版 Codex 另寫 `auth_mode: "chatgpt"`（原始碼、文件）。`access_token` 是 JWT，本機那份的效期是 240 小時（`exp` 減 `iat`），payload 的 `https://api.openai.com/auth` 物件帶 `chatgpt_account_id`，值和 `tokens.account_id` 相同（實測）。Codex 在 `exp` 剩 5 分鐘內或 `last_refresh` 超過 8 天時更新 token，新的 refresh token 取代舊的、寫回 `auth.json`（原始碼；文件只寫「about 8 days」） |
| 端點與驗證 | `POST https://chatgpt.com/backend-api/codex/responses`，`Authorization: Bearer <access token>`（原始碼、實測）。Codex 另送 `chatgpt-account-id`、`originator: codex_cli_rs`、`User-Agent: codex_cli_rs/…`、`version` 等標頭（原始碼）；只送 `Authorization` 與 `content-type`、`User-Agent` 用 URLSession 的格式、不送 `Accept` 時一樣成功，不送 `chatgpt-account-id` 也成功（實測） |
| 系統指示 | 頂層 `instructions`，可有可無；用量的 `attribution.request_fields.instructions` 有計入 token（實測） |
| 訊息角色與多輪歷史 | `input` 訊息陣列，`content` 為純文字字串的 `user`、`assistant` 都被接受，多輪歷史有被讀到（實測：記住前一輪說的顏色） |
| 輸出上限 | `max_output_tokens`，選填；16 時回 `response.incomplete`、`incomplete_details.reason` 為 `max_output_tokens`；8 時回 HTTP 400，OpenAI 格式 `{"error":{"message":"Invalid 'max_output_tokens': integer below minimum value. Expected a value >= 16, but got 8 instead.","type":"invalid_request_error","param":"max_output_tokens","code":"integer_below_min_value"}}`（實測） |
| 伺服器端保存 | `store` 必須是 `false`；`true` 時回 HTTP 400 `{"detail":"Store must be set to false"}`（實測） |
| 串流格式 | 和 OpenAI Responses API 相同：`response.created`、`response.in_progress`、`response.output_item.added`、`response.content_part.added`、`response.output_text.delta`、`response.output_text.done`、`response.content_part.done`、`response.output_item.done`、`response.completed`，另多一則 `response.metadata`（實測） |
| 結束方式 | `response.completed` 與 `response.incomplete`（實測）；`response.failed` 與 `error` 事件、其中的代碼與 OpenAI 相同，另有 `usage_not_included`（原始碼，沒有觸發） |
| 實際回應的模型 | 結束事件的 `response.model`，請求 `gpt-6-luna` 時回 `gpt-6-luna`（實測） |
| token 用量 | 欄位與 OpenAI 相同：`input_tokens`、`input_tokens_details.cached_tokens`、`output_tokens`、`output_tokens_details.reasoning_tokens`，另有 `attribution`（實測）。快取沒有測到：約 4,200 token 的同一段請求連送兩次、加上 `prompt_cache_key` 再送兩次，`cached_tokens` 都是 0（實測），所以「`input_tokens` 含快取」沿用 OpenAI 的口徑，沒有驗證 |
| 模型清單 | `GET /models?client_version=<版號>` 回 `models` 陣列，每項有 `slug`、`visibility`（`list` 或 `hide`）、`available_in_plans`；本次 `visibility` 為 `list` 的有 `gpt-6.2-sol`、`gpt-6.2-astra`、`gpt-6.1-terra`、`gpt-6.1-sol`、`gpt-6-astra`、`gpt-6-sol`、`gpt-6-luna`、`gpt-5.6-luna`（實測） |
| 金鑰無效 | 無法解析的 token 回 HTTP 401 `{"detail":"Could not parse your authentication token. Please try signing in again."}`（實測）；過期的 token 沒有測（手上沒有過期的 token） |
| 不支援的模型 | HTTP 400，同時帶 `detail` 與 OpenAI 格式的 `error`：`{"detail":"The 'lkai-nonexistent-model' model is not supported when using Codex with a ChatGPT account.","error":{"type":"invalid_request_error","code":"model_not_found","message":"…同上…","subreason":"model_not_in_accessible_catalog"}}`（實測） |
| 方案用量 | 回應標頭 `x-codex-plan-type`、`x-codex-primary-used-percent`、`x-codex-primary-window-minutes`、`x-codex-primary-reset-at` 等；Plus 的視窗是 10080 分鐘（7 天），和開發者自己使用 Codex 共用（實測）。用完時是 HTTP 429，`error.type` 為 `usage_limit_reached`，帶 `plan_type`、`resets_at`（epoch 秒）、`limit_window_minutes`；方案不含 Codex 時 `error.type` 為 `usage_not_included`；429 的 `error.type` 為 `insufficient_quota` 或 `error.code` 為 `insufficient_quota`、`credit_balance_exhausted`、`organization_usage_limit_exceeded` 時是額度（以上原始碼，沒有觸發） |
| 錯誤格式 | 三種：只有 `{"detail":"…"}`（401、`store` 為 true 的 400）；同時帶 `detail` 與 `error`（模型不支援的 400）；只有 OpenAI 格式的 `error`（`max_output_tokens` 低於 16 的 400）（實測） |
| 拒答、服務過載、context window | 沒有實測：拒答要送出真的有害的內容；過載無法以正常請求觸發；context window 要送超過上限的輸入。原始碼的處理與 OpenAI 相同（`cyber_policy`、`bio_policy`、`server_is_overloaded`、`context_length_exceeded`） |
| CI 的使用規則 | 文件：ChatGPT 登入「Do not use this workflow for public or open-source repositories」，沒有寫原因；要用在 CI 時，runner 必須是「trusted private infrastructure」，`auth.json` 每個 runner 或每條依序執行的 workflow 一份，不要在並行的工作或多台機器共用；短暫的 runner 要在每次執行後把 Codex 更新過的 `auth.json` 存回安全的儲存位置，不是存回原本的種子。文件沒有寫 GitHub secret 怎麼寫回，也沒有寫 access token 的效期 |

**目前的程式碼**（2026-12-05 讀取 `main` 的 `de46245`）：

- `LKOpenAIClient` 的 `makeURLRequest(for:)` 送 `POST https://api.openai.com/v1/responses`，標頭只有 `Authorization` 與 `content-type`；內容由 private 的 `encodeBody(for:)` 以 `JSONEncoder()` 編碼 `LKOpenAIResponsesRequestBody(request:shouldStoreResponses:)`；`httpError` 只有一行 `LKOpenAIErrorBody(text: body)?.error.httpError(statusCode: statusCode)`；`makeEventMapper()` 回傳 `LKOpenAIStreamState()`。`LKOpenAIErrorBody.Detail` 解碼 `message`、`type`、`code` 三個 Optional 字串，多出的欄位不影響解碼。
- `LKOpenAIStreamEvent` 依 `type` 分派 `response.output_text.delta`、`response.refusal.delta`、`response.refusal.done`、`response.completed`、`response.incomplete`、`response.failed` 與 `error`，其餘一律略過，所以 `response.metadata` 會被略過。
- `lkai`：`LKAIChatProvider` 有 `anthropic`、`openai`、`google` 三個 case，`apiKeyEnvironmentName` 與 `makeClient(apiKey:urlSession:)` 各有三個分支。`LKAIChatInput.init` 依序檢查第 1 到第 10 條輸入規則，`makeAPIKey(apiKey:provider:environment:)` 先用 `--apiKey`，再用環境變數，回傳 `LKAIAPIKey`。說明的環境變數清單由 `LKAIChatProvider.allCases` 產生（String Catalog 的 `cli.help.discussion`）。
- 行程測試的環境由 `LKAICommandTestSupport` 決定：移除以 `LKAI_` 開頭、以 `_API_KEY` 結尾的變數；`LKAIChatProviderTests` 有一個測試要求每家的環境變數都符合這個樣式。
- 三家測試的 `makeClient(events:)`（`LKAnthropicClientTestSupport`、`LKOpenAIClientTestSupport`、`LKGeminiClientTestSupport`）都是同樣三行：建立 `LKAIMockHTTPClient`、`yield(lines: LKAIServerSentEventTestSupport.lines(of: events))`、`finish()`，只差建立的 client 型別。

**清單第 6 章與第 7 章中屬於這家的項目**：

- 第 6 章目前沒有已定好的事；本次的決定在封存時寫進第 3 章與第 4 章。
- 第 7 章：
  - 「`makeURLRequest(for:)` 的網址檢查與 `encodeBody(for:)` 各寫一份」，重新評估的時機包含下一家供應商的第一組任務：Codex 的請求內容和 OpenAI 完全相同，本 change 把 OpenAI 的編碼移進 `LKOpenAIResponsesRequestBody`，兩個 client 共用，不收進 `LKAICore`，見決策「請求內容與串流事件沿用 OpenAI 的實作，編碼移進 LKOpenAIResponsesRequestBody」。`.convertToSnakeCase` 的候選方案不在本 change 評估：Codex 沒有新的請求格式，不構成「改編碼設定」。
  - 「三家測試的 `makeClient(events:)` 只差 client 型別」，由下一家供應商的 change 處理：本 change 處理，見決策「推送事件的替身工廠收進 LKAITestSupport」。
  - 「`LKOpenAIStreamEvent` 的 `Response` 不論事件種類都解碼 `error` 與 `incomplete_details`」：實測 Codex 的 `response.completed` 帶 `"error": null`，形狀和 OpenAI 相同，維持「留給之後」。
  - 「「401、402、403、429 以外的 4xx 帶訊息」的規則在 `LKOpenAIErrorBody` 與 `LKGeminiErrorBody` 各有一份」，觸發條件是「第三家也寫這條時」：Codex 只有 `detail` 的格式要套同一條規則，是第三份。本 change 處理，見決策「4xx 帶訊息的規則收成 LKAIError 的 package 函式，依預設分類判斷」。
  - 其餘項目不屬於這家。

**相關的過去決定**（`spectra decisions`）：

- `add-cli-chat-command` / 「API 金鑰：--apiKey 優先，其次是供應商的環境變數」：照做。codex 的 access token 走同一條路，`--apiKey` 優先，其次是 `LKAI_CODEX_ACCESS_TOKEN`。
- `04-add-gemini-provider` / 「金鑰遮蔽由 LKAICore 的 LKAIAPIKey 保證，三個遵循保留」：照做，token 以 `LKAIAPIKey` 保存；讀 `unredactedValue` 的位置多一處，見決策「access token 的到期時間與帳號 ID 由 LKOpenAICodexAccessToken 讀取」。
- `02-add-openai-provider` 的 Non-Goals「`OpenAI-Organization`、`OpenAI-Project` 標頭與自訂端點：端點固定為 OpenAI 官方網址。」：照做，Codex 的端點同樣固定、不讓呼叫端指定。
- `02-add-release-automation` / 「供應商與模型：優先順序由 script 決定，只留一組預設值，驗證交給 lkai」：不變。`release.sh` 原樣把供應商交給 `lkai`；本 repo 沒有 Codex 的 secret，選 codex 時 `lkai` 在送出前以缺少憑證拒絕。

## Goals / Non-Goals

**Goals:**

- `lkai --provider codex` 以 `LKAI_CODEX_ACCESS_TOKEN`（或 `--apiKey`）的 access token 送出一次對話，輸出、警告、錯誤與退出碼的規則和其他三家相同。
- access token 過期時，`lkai` 在送出前失敗，訊息寫出到期時間與更新的方式。
- App 透過 `import LKAIKit` 看不到任何 Codex 的型別。
- Codex 的請求內容、串流對應與 OpenAI 共用同一份實作，之後修改 OpenAI 的對應時 Codex 一起受惠。

**Non-Goals:**

- 更新 token：不讀 refresh token、不呼叫 `auth.openai.com/oauth/token`、不寫回 `auth.json` 或 secret。理由見決策「只讀 access token，不更新 token、不寫回」。
- 登入：不實作瀏覽器或 device code 的登入流程，access token 由使用者在自己的電腦以 Codex CLI 登入後取得。
- OpenAI 的「Sign in with ChatGPT」路線：使用者選擇 `auth.json`。
- 讓 App 使用 Codex：不加公開 API、不改 `Exports.swift` 與 `ExportsTests`。
- 本 repo 的發版流程使用 Codex：不改 `release.yml`、`release.sh` 與 repository secret；release-automation spec 只改發版 script 測試清除環境變數的規則，見決策「CI 與發版 script 測試的憑證規則補上 LKAI_CODEX_ACCESS_TOKEN」。
- 讀取 `auth.json` 檔案：`lkai` 只讀環境變數或 `--apiKey`，不讀 `~/.codex` 或 `CODEX_HOME`。
- 模型清單：不呼叫 `GET /models`，模型由 `--model` 指定、交給服務檢查。
- 方案用量的回應標頭（`x-codex-*`）：不讀，不放進結果。
- WebSocket 傳輸、`prompt_cache_key`、`reasoning`、`include` 等 Codex CLI 會送的欄位：不送。
- 修改 `LKAICore` 的公開 API 或共同流程。例外有兩個，都不改公開 API：`LKAIAPIKey.swift` 的註解，程式不變，見決策「access token 的到期時間與帳號 ID 由 LKOpenAICodexAccessToken 讀取」；`LKAIError` 新增一個 `package` 函式，見決策「4xx 帶訊息的規則收成 LKAIError 的 package 函式，依預設分類判斷」。

## Decisions

### Codex client 放在 LKAIOpenAI，以 package 存取層級宣告

`LKOpenAICodexClient` 與 `LKOpenAICodexAccessToken`、`LKOpenAICodexErrorBody` 都放在 `LKAIOpenAI` target，型別與成員最高只到 `package`，沒有任何 `public` 宣告。`package` 的符號只有同一個 package 的模組看得到，`lkai`（`LKAIKitCLI`）可以用；外部的 App 依賴的是 `LKAIKit` product，看不到。

- 這偏離第 3 章的兩條：「新增供應商要動 `Package.swift` 的三處、`Exports.swift` 與 `ExportsTests`」，以及每家供應商 spec 的「Availability through LKAIKit」。理由是使用者決定 App 不開放，`package` 存取層級讓編譯器保證這件事。
- 型別名稱照供應商 target 的規則 `LK<供應商><名稱>`：target 是 `LKAIOpenAI`，所以是 `LKOpenAICodex…`。
- 替代方案：
  - 新 target `LKAICodex`，只依賴 `LKAICore`、不放進 `LKAIKit` 的依賴：同樣讓 App 用不到，但要複製一份 Responses 的請求內容、事件解碼與 mapper，之後兩邊要同步修改。不採用。
  - 新 target `LKAICodex` 依賴 `LKAIOpenAI`：違反「供應商 target 只依賴 `LKAICore`」。不採用。
  - 放在 `LKAIKitCLI`：mapper 與錯誤格式在 `LKAIOpenAI`，CLI 用不到 internal 的型別，要把它們改成 `package`，而且 CLI target 會混進供應商的協定細節。不採用。

### 端點使用 Codex 的 backend-api，不帶 Codex CLI 的身分標頭

client 送 `POST https://chatgpt.com/backend-api/codex/responses`，標頭只有 `Authorization: Bearer <access token>`、`content-type: application/json`，以及讀得到帳號 ID 時的 `chatgpt-account-id`。不送 `originator`、`version`、`session-id`，也不自訂 `User-Agent`（用 `URLSession` 的預設值）。

- 實測只送這些標頭就成功（Context）。`originator: codex_cli_rs` 是 Codex 判斷「官方客戶端」的值（原始碼 `is_first_party_originator`），送它等於冒用 Codex CLI 的身分，所以不送。
- 端點沒有公開文件，OpenAI 可能修改或封鎖，風險見 Risks。端點固定，不讓呼叫端指定，與 `02-add-openai-provider` 的 Non-Goals 一致。

### 只讀 access token，不更新 token、不寫回

client 與 `lkai` 只使用 access token。不讀 refresh token、不呼叫更新 token 的端點、不寫任何檔案。

- CI 的 runner 每次都從同一份 secret 開始。Codex 更新 token 時 refresh token 會輪替（原始碼：新的 refresh token 取代舊的；文件：要存回「the refreshed file that Codex produced during the run, not the original seed」）。`lkai` 若自己更新，secret 裡的 refresh token 就失效；若 secret 是開發機那份 `auth.json` 的複本，開發機上的 Codex CLI 也會被登出。
- 要依官方做法存回，GitHub 的 `GITHUB_TOKEN` 不能寫 repository secret，要另外準備有寫入權限的 personal access token，還要另做一次 CI 專用的登入；`lkai` 也要能在送出前非同步地更新 token，`LKAIServerSentEventChatStreaming.makeURLRequest(for:)` 是同步的，得修改 `LKAICore` 的共同流程。這些成本換來的只是「不必每 10 天更新一次 secret」，使用者選擇只讀。
- 代價：access token 過期後要手動更新 secret，見 Risks。

### 憑證以 access token 傳入，環境變數是 LKAI_CODEX_ACCESS_TOKEN

`lkai` 的 `--provider codex` 讀 `--apiKey`，其次是 `LKAI_CODEX_ACCESS_TOKEN`，值是 `auth.json` 的 `tokens.access_token`；CLI 內部仍以 `LKAIAPIKey` 保存，`LKAIChatProvider.apiKeyEnvironmentName` 回傳 `LKAI_CODEX_ACCESS_TOKEN`。

- 只放 access token：CI 拿到的是效期最多約 10 天的 token，長效的 refresh token 不進 CI，外洩時影響較小；`lkai` 也用不到 refresh token。帳號 ID 與到期時間都在 access token 的 JWT 裡，不需要 `auth.json` 的其他欄位。
- 名稱不叫 `LKAI_CODEX_API_KEY`：值不是 API 金鑰，叫 access token 才不會讓人放錯東西。`apiKeyEnvironmentName` 這個屬性名不改：CLI 把每家的憑證都當成 `--apiKey` 的值處理，改名要動所有呼叫處，換來的只是名稱精確。
- 替代方案「整份 `auth.json`」：更新 secret 時不必 `jq`，但 secret 會帶著 refresh token。使用者選擇只放 access token。

### access token 的到期時間與帳號 ID 由 LKOpenAICodexAccessToken 讀取

新增 `package struct LKOpenAICodexAccessToken`，以 `LKAIAPIKey` 建立，讀出 `expiration: Date?`（payload 的 `exp`，epoch 秒）與 `accountID: String?`（payload 的 `https://api.openai.com/auth` 物件中的 `chatgpt_account_id`）。

- 讀取寬鬆：token 不是三段以 `.` 分隔的 JWT、payload 不是 base64url 或不是 JSON、欄位不存在或型別不對時，對應的值是 nil，不丟出錯誤。理由是 OpenAI 之後換成不透明的 token 時，`lkai` 不該因此無法送出；讀不到時就跳過到期檢查、不送帳號 ID，交給服務判斷。
- 解碼經 `LKAISnakeCaseJSON`。`https://api.openai.com/auth` 含 `:`、`/`、`.`，不能寫成 Swift 的 case 名稱，case 名稱只能和鍵不同，所以這個鍵要寫 raw value；它沒有底線，snake_case 轉換不改它，raw value 才比對得到。這是第 3 章「手寫的鍵不寫 raw value」的例外，原因寫在型別的說明；`exp` 能直接寫成 case 名稱，所以不寫 raw value。內層的 `chatgpt_account_id` 照規則寫成 `chatgptAccountId`、不寫 raw value。
- 它不保存 token、只保存讀出的兩個值；三個描述遵循不含帳號 ID，description 固定為 `LKOpenAICodexAccessToken(redacted)`。
- 第三輪審查（spectra-review 指出測試的 token 沒有一個 payload 含 `-` 或 `_`，需要補一個 `=` 的那一列預期的兩個值又都是 nil，`-`、`_` 的替換或補 `=` 寫錯時測試照樣通過）後，codex-provider「access tokens」範例表加一列：payload 的 base64url 文字含 `-` 與 `_`、要補一個 `=`，預期讀出 2100-01-01T00:00:00Z 與 `acct-test-456`（任務 8.1）。JSON 文字都是 ASCII，推算 base64url 只有在 3 個位元組一組的第三個位元組是 `>`、`~`（得到 `-`）或 `?`、DEL（得到 `_`）時才會出現這兩個字元，所以這一列的 payload 多一個 `note` 欄位放 `>` 與 `?`；讀取時不認得的欄位略過。
- `accountID` 是 internal：只有同一個 target 的 `LKOpenAICodexClient` 讀它，`lkai` 只讀 `expiration`。帳號 ID 是使用者的識別資料，宣告成 `package` 時 `LKAIKitCLI` 讀得到，之後在 `lkai` 加診斷輸出時編譯器不會擋，帳號 ID 可能進 CI 的 log。任務 2.1 以 `package let accountID` 完成；第三輪審查（fable 指出）後改成 internal，`init(_:)` 與 `expiration` 維持 `package`（任務 8.2）。測試以 `@testable import LKAIOpenAI` 讀它，不受影響；codex-provider「Availability inside the package only」要求的是最高 `package`，也不受影響。
- 讀 `unredactedValue` 的位置多一處：`LKOpenAICodexAccessToken` 的 init。第 3 章 grep 檢查的預期結果要加上它；`lkai` 本身不新增讀取的位置。
- `LKAIAPIKey`（`Sources/LKAICore/Networking/LKAIAPIKey.swift`）的型別說明與 `unredactedValue` 的說明都寫「只有三種用途可以讀原始值」：組 HTTP 請求、把金鑰交給 client、遮蔽輸出中的金鑰。讀出 access token 的 claims 不屬於這三種，所以兩段註解都補上第四種用途；只改 `///` 註解，程式與存取層級不變。owner 於 2026-12-05 決定改註解：不改的話，註解會和實際的讀取位置不一致。同一天審查後（fable 指出 `LKAICore` 的說明點名了 `LKAIOpenAI` 的型別，允許清單從用途類別變成呼叫點清單），owner 決定第四種用途改寫成類別「讀出憑證內容中的資訊（例如 JWT 的 claims），只保留讀出的值」，不點名任何供應商的型別；具體的位置只留在 `docs/adding-a-provider.md` 第 3 章的 grep 允許清單（任務 6.1；任務 4.3 以點名型別的寫法完成）。第二輪審查（fable 指出「讀出憑證內容中的資訊」字面上也涵蓋金鑰的前綴或末四碼這類密鑰的片段）後，owner 決定再收窄為「讀出憑證內含、本身不是密鑰的資訊（例如 JWT 的 claims）；不保留原始值，也不保留它的片段」，同樣只改 `///` 行、不點名供應商（任務 7.2）。
- 替代方案：在 `makeURLRequest(for:)`（已允許讀取的位置）讀帳號 ID、在 `lkai` 自己解析到期時間：解析 JWT 的程式會有兩份，`lkai` 也會多一處讀取。不採用。

### lkai 在送出前拒絕已過期的 access token

`LKAIChatInput` 在第 10 條規則（有憑證）之後加第 11 條：`--provider codex`，而且 `LKOpenAICodexAccessToken` 讀得到的 `expiration` 不晚於目前時間時，以 `LKAIChatInputError.expiredCodexAccessToken(expiration: Date)` 拒絕，退出碼 64。判斷寫在 `LKAIChatProvider` 的 `validateCredential(_:now:)`，`LKAIChatInput.init` 解析出憑證後呼叫它。

- 訊息寫出到期時間（ISO 8601 的 UTC 格式，例如 `1970-01-01T00:00:01Z`）、`LKAI_CODEX_ACCESS_TOKEN`，以及更新的方式：在登入 Codex 的電腦執行 `codex` 讓它更新 `~/.codex/auth.json`，再把新的 `tokens.access_token` 放進環境變數。
- 放在 `lkai` 而不是 client：client 回報錯誤只能用 `LKAIError`，`.invalidAPIKey` 沒有訊息，App 與使用者分不出是過期還是放錯；`lkai` 的輸入錯誤可以寫出完整的處理方式。client 不檢查到期時間，過期的 token 由服務回 401，經預設分類成為 `.invalidAPIKey`。
- 放在 `LKAIChatProvider` 的窮舉 `switch`：`anthropic`、`openai`、`google` 直接返回，`codex` 檢查到期時間。下一家有到期時間的憑證加 case 時，編譯器會要求決定它的檢查，不必靠人記得。任務 3.3 原本以 `provider == .codex` 寫在 `LKAIChatInput.init`；2026-12-05 審查後（fable 指出等號比對不會被編譯器提醒，`LKAIChatProvider` 的「新增供應商時只改這個型別」也不再成立），owner 決定收進來（任務 6.2），行為不變。
- 目前時間由呼叫端以 `now` 傳入：`LKAIChatInput` 傳 `Date()`。`LKAIChatInput` 的測試用 `exp` 為 1（1970 年）與 4102444800（2100 年）的 token，結果不受執行時間影響；`validateCredential(_:now:)` 的測試以固定的 `now` 確認「`exp` 剛好等於 `now`」時拒絕。第二輪審查（opus 指出兩個 `now` 都早於執行時間，實作改用 `Date()` 時各列照樣通過）後，加一列 `exp` 與 `now` 都是 4102444800 的 codex：`now` 晚於執行時間，實作忽略 `now` 或把 `<=` 寫成 `<` 時都會失敗（任務 7.1）。
- 下一家有到期時間的憑證，除了在 `validateCredential(_:now:)` 加分支，還要一併修改 cli-chat「Codex access token expiry check」（它寫明其他供應商不檢查到期時間）、新增或泛化 `LKAIChatInputError` 的 case、`LKAICLIText` 與 String Catalog 兩種語言的訊息，以及輸入規則的範例表；寫進 `docs/adding-a-provider.md` 第 3 章（任務 7.3）。第三輪審查後補三件事：手冊這一條寫明測試除了「`exp` 剛好等於 `now`」的邊界，還要有一列 `exp` 與 `now` 都晚於執行時間，成套要改的清單加上 `LKAIChatProviderTests` 與 `LKAICommandTests` 的列（任務 7.1 學到的事原本只記在這裡，opus 指出）；手冊這一條指回第 7 章「互相引用」那一列，`validateCredential(_:now:)` 的說明加一行 Note 指向手冊，下一家加分支前就看得到要一起決定的事（fable 指出原本只有第 7 章指向第 3 章）；`LKAIChatProvider` 型別說明的第二個 Note 不再以「只有」列舉要改的情形（原本寫 String Catalog 只有值不是 API 金鑰時要加說明，和手冊「憑證有到期時間時也要加訊息」衝突，opus 指出），改成視情況修改、清單以手冊為準（任務 8.3、8.4）。
- `LKAIChatProvider` 與 `LKAIChatInputError` 因此互相引用（後者的訊息讀 `LKAIChatProvider.codex.apiKeyEnvironmentName`）。兩者都在 `LKAIKitCLI` 的輸入檢查這一層，沒有模組層級的循環；為了一個函式另立錯誤型別再轉換，多一層而沒有好處，所以接受。出現第二種憑證檢查（第二家有到期時間的憑證、即將到期的警告、`nbf`、格式檢查）時，一起決定錯誤 case 是否改由 associated value 帶環境變數名稱、`validateCredential` 要不要改成回傳結果、`LKAIChatInput.init` 的 `Date()` 要不要從 `execute` 傳入；記在 `docs/adding-a-provider.md` 第 7 章（任務 7.3）。

### chatgpt-account-id 標頭在讀得到帳號 ID 時才送

`LKOpenAICodexClient` 在 init 以 `LKOpenAICodexAccessToken` 讀出帳號 ID 並保存；讀得到時，每個請求帶 `chatgpt-account-id`，讀不到時不帶。

- Codex CLI 每次都送；實測個人 Plus 帳號不送也成功。帳號屬於多個 workspace 時，這個標頭決定使用哪一個（原始碼的用途，沒有實測），所以跟著送。
- 帳號 ID 不是密鑰，但屬於使用者的識別資料，所以同樣不出現在 client 的描述與 `Mirror`。

### 請求內容與串流事件沿用 OpenAI 的實作，編碼移進 LKOpenAIResponsesRequestBody

`LKOpenAIClient` 的 private `encodeBody(for:)` 移到 `LKOpenAIResponsesRequestBody`，成為 internal 的 `static func encodedData(for request: LKAIChatRequest, shouldStoreResponses: Bool) throws(LKAIError) -> Data`，兩個 client 都呼叫它；Codex 一律傳 `shouldStoreResponses: false`。`makeEventMapper()` 回傳 `LKOpenAIStreamState()`。

- 實測 Codex 接受 `LKOpenAIClient` 送出的請求內容原樣、事件格式相同（Context），所以共用同一份實作；OpenAI 的行為不變，由 openai-provider 既有的測試把關。
- Codex 不提供 `shouldStoreResponses`：`store: true` 會被拒絕（實測），提供這個設定只會讓呼叫端選到必定失敗的值。
- 輸出上限照原樣送出，小於 16 時由服務以 OpenAI 格式的 400 拒絕，經 OpenAI 的規則成為帶訊息的 `.invalidRequest`，和 `LKOpenAIClient` 相同。
- 替代方案：Codex 自己寫一份 `encodeBody(for:)`：三家 client 已各有一份，再多一份同樣的程式。不採用。
- 反向義務：Codex 沒有自己的一份，`LKOpenAIResponsesRequestBody`、`LKOpenAIStreamEvent`、`LKOpenAIStreamState`、`LKOpenAIErrorBody`，或 codex-provider 引用的 openai-provider requirement（Responses API request、Stream text mapping、Finish and refusal mapping、Responding model、Usage mapping、Error mapping）一改，Codex 的行為跟著改。修改它們的 change，proposal 要列出對 codex-provider 的影響，並以 `LKOpenAICodexClientLiveTests` 重新確認；端點被封鎖或沒有可用的 token、無法確認時，記在那個 change 的 Risks。這條寫在 `docs/adding-a-provider.md` 第 3 章（任務 6.5）。第二輪審查後補三件事：清單補上漏掉的「Responses API request」（三方審查都指出）；四個型別的說明各加一行指回手冊、`AGENTS.md`「改之前先讀」補上修改這四個型別的情形，因為只改程式的 change 讀不到手冊（fable）；寫出無法確認時記在 Risks（任務 7.2、7.3）。第三輪審查（fable 指出共用型別只是列舉的清單）後寫明判準與同步點：`LKOpenAICodex*.swift` 直接或間接用到的 `LKAIOpenAI` internal 型別都算共用，目前是這四個；共用的型別增減時，同步修改型別說明的 Note、`AGENTS.md` 的架構段與「改之前先讀」，以及手冊這一條。`AGENTS.md` 的架構段原本只列 `LKOpenAIResponsesRequestBody` 與 `LKOpenAIStreamState`，補齊四個（任務 8.4）。
- 分歧的出口：兩家的格式出現差異時，在 Codex 這一側分開（自己的型別或處理），不在 OpenAI 的型別加以供應商為名的分支或旗標；與供應商無關的參數可以，先例是 `encodedData(for:shouldStoreResponses:)`（任務 6.5、7.3）。

### HTTP 錯誤先判斷方案用量，再套 OpenAI 的規則，最後處理只有 detail 的格式

`LKOpenAICodexClient.httpError(statusCode:headers:body:)` 依序套用：

1. 內容是 OpenAI 格式（`LKOpenAIErrorBody` 解得出來），而且 `error.type` 是 `usage_limit_reached` 或 `usage_not_included`：回報 `.quotaExceeded`。
2. 內容是 OpenAI 格式：回傳 `LKOpenAIErrorBody.Detail.httpError(statusCode:)` 的結果，不是 nil 時就用它。
3. 內容是帶字串 `detail` 的 JSON 物件（`LKOpenAICodexErrorBody`）：回傳 `LKAIError.defaultInvalidRequest(httpStatusCode:message:)` 帶 `detail` 的結果，也就是預設分類把狀態碼歸為無效請求（目前是 401、402、403、429 以外的 4xx）時，回報帶 `detail` 的 `.invalidRequest`，其餘為 nil。
4. 其餘回傳 nil，交給共同流程的預設分類。

- `usage_limit_reached` 回報 `.quotaExceeded`、不是 `.rateLimited`：Plus 的視窗是 7 天（實測標頭），重試沒有意義；`usage_not_included` 是方案不含 Codex，同樣不能重試。這兩個 `error.type` 只依原始碼，形狀不符時落到第 2 步或預設分類，429 成為 `.rateLimited`，CI 仍然失敗、只是被標成可重試。
- 第 3 步的狀態碼條件與 OpenAI 規則相同，兩者呼叫同一個函式：401 由預設分類成為 `.invalidAPIKey`，`detail` 的文字不保留，和 OpenAI 一致。
- 同時帶 `detail` 與 `error` 的回應（模型不支援）在第 2 步就成為帶 `error.message` 的 `.invalidRequest`，兩者文字相同。

### 4xx 帶訊息的規則收成 LKAIError 的 package 函式，依預設分類判斷

`Sources/LKAICore/Chat/LKAIError.swift` 新增 `package static func defaultInvalidRequest(httpStatusCode: Int, message: String?) -> LKAIError?`：`LKAIError(httpStatusCode: httpStatusCode, retryAfter: nil)` 是 `.invalidRequest` 時，回傳 `.invalidRequest(message: message)`；其餘為 nil，由呼叫端回傳 nil、交給共同流程的預設分類。`LKOpenAIErrorBody.Detail.httpError(statusCode:)`、`LKGeminiErrorBody` 的 `httpError(statusCode:)` 與 `LKOpenAICodexClient.httpError(statusCode:headers:body:)` 的第 3 步，都把 `case 401, 402, 403, 429` 的 `switch` 換成呼叫它。

- 觸發：`docs/adding-a-provider.md` 第 7 章的這一項寫明「第三家也寫這條時，收成 `LKAICore` 的一個 `package` 函式，並同時修改兩家的 spec」，Codex 是第三家。使用者在 2026-12-05 決定在本 change 處理。
- 依預設分類判斷，而不是在函式裡再列一次 401、402、403、429：這條規則其實是「預設分類歸為無效請求的狀態碼，供應商有訊息時帶上訊息」。狀態碼只寫在 `init(httpStatusCode:retryAfter:)` 一處，之後修改預設分類（例如讓 408 可重試）時，三家的帶訊息規則一起跟著改，不會出現預設分類說可重試、供應商卻回報無效請求的情形。`init(httpStatusCode:retryAfter:)` 本身不變。
- spec：openai-provider 與 gemini-provider 的「Error mapping」把「a 4xx status other than 401, 402, 403, and 429」改成「the default HTTP status classification of the chat-client capability reports as invalid request」，codex-provider 的第 3 步同樣這樣寫。目前預設分類把 401、402、403、429 以外的 4xx 都歸為無效請求，所以三家的行為不變，既有測試的名稱、期望值與測試數都不變。chat-client spec 不變：預設分類本身沒有改。
- Anthropic 不使用它：anthropic-provider 的「Error mapping」依 `error.type` 分類，不看狀態碼。
- 不違反「供應商的 change 不得為了自己的格式修改 LKAICore 的共用公開型別」（`docs/spectra/config.yaml`）：新函式是 `package` 存取層級，`LKAIError` 的公開 API 不變；它也不是 Codex 自己的格式，而是三家共用的規則。
- 名稱是 `defaultInvalidRequest`：它回傳的是「預設分類的無效請求，帶上供應商的訊息」，名稱帶 default，呼叫端讀得出它依預設分類判斷、其他狀態碼為 nil；說明也寫出 nil 的意思。任務 2.5 以 `invalidRequest(httpStatusCode:message:)` 完成，和 `case invalidRequest(message:)` 同名，呼叫端的 `return LKAIError.invalidRequest(...)` 讀起來像「其餘一律是無效請求」；2026-12-05 審查後（fable 指出）owner 決定改名（任務 6.1），行為不變。
- 替代方案：
  - 函式裡寫死 401、402、403、429，spec 不改：修改預設分類時，三家仍然會把那個狀態碼回報成無效請求，蓋過預設分類，正是第 7 章擔心的情形。不採用。
  - 維持三份、只在第 7 章記下第三份：使用者選擇收成一份。

- 判斷準則（`docs/adding-a-provider.md` 第 3 章，任務 6.5）：不改公開 API、不含單一供應商的格式、第 7 章已記下觸發條件，三者都符合時，可以在供應商的 change 內為 `LKAICore` 加 `package` 成員並同步修改受影響的各家 spec。第二輪審查（fable 指出母規則只管共用公開型別，準則的適用範圍不明）後寫明：準則適用於供應商的 change 在 `LKAICore` 新增的任何 `package` 成員，不符合時另開前置 change；第 7 章補一列可預見的項目：第二家要讀 JWT 的 claims 時，把切段與 base64url 解碼收成 `LKAICore` 的 `package` 型別（任務 7.3）。第三輪審查（fable 指出修改既有的 `package` 宣告，例如把 `makeURLRequest(for:)` 改成 async、改 `makeStream(for:)` 的分框，母規則與準則都管不到）後，適用範圍改成供應商的 change 在 `LKAICore` 新增或修改的任何 `package` 成員；共用公開型別照母規則另開 change，不適用這個準則（任務 8.4）。

### 串流中的錯誤沿用 OpenAI 的規則

`error` 事件與 `response.failed` 由 `LKOpenAIStreamState` 依 OpenAI 的代碼規則處理，Codex 不另外處理任何代碼。

- 原始碼的串流代碼除了 `usage_not_included` 都在 OpenAI 的規則中。`usage_not_included` 在串流中會成為說明含代碼的 `.invalidResponse`（不可重試），和 HTTP 路徑的 `.quotaExceeded` 不同；兩者都不可重試，`lkai` 都以退出碼 1 結束，說明都看得到代碼，所以不為一個沒有觸發過的代碼替 mapper 加分支。

### 行程測試改為移除每家供應商的環境變數

`LKAICommandTestSupport` 建立行程的環境時，移除 `LKAIChatProvider.allCases` 每家的 `apiKeyEnvironmentName`，不再用「以 `LKAI_` 開頭、以 `_API_KEY` 結尾」的樣式。`LKAIChatProviderTests` 中要求環境變數符合該樣式的測試，改成驗證「移除後的環境不含任何一家的環境變數」。

- `LKAI_CODEX_ACCESS_TOKEN` 不符合原本的樣式；不改的話，開發者的環境有這個變數時，行程測試會帶著真的 token 執行，可能送出實際請求。
- 從 `allCases` 產生，之後新增供應商時不必再記得這條樣式。

### CI 與發版 script 測試的憑證規則補上 LKAI_CODEX_ACCESS_TOKEN

continuous-integration spec 的「Unit tests without real API keys」與 release-automation spec 的「Release script test isolation」，都以「以 `LKAI_` 開頭、以 `_API_KEY` 結尾」指供應商的憑證，`LKAI_CODEX_ACCESS_TOKEN` 不符合。兩條規則改成在樣式之外明列 `LKAI_CODEX_ACCESS_TOKEN`：

- CI：CI job 不定義 `LKAI_CODEX_ACCESS_TOKEN`，讀它的實際 API 測試在 CI 顯示為略過。`ci.yml` 目前沒有定義任何憑證，不用修改；寫進 spec，之後有人在 `ci.yml` 加上這個變數時就違反 spec。
- 發版 script 的測試：`run-tests.sh` 的 `clear_test_environment` 在樣式比對之外另外 `unset LKAI_CODEX_ACCESS_TOKEN`。檔頭與函式上方的註解原本寫「新增供應商時這裡不必修改」，改成：環境變數符合 `LKAI_<名稱>_API_KEY` 的供應商不必修改，不符合的要加在這裡。`ci.yml`「執行發版 script 的測試」step 上方列出清除變數的註解跟著加上。新增 `test-run-tests.sh`，確認每個測試函式開始時 `LKAI_OPENAI_API_KEY` 與 `LKAI_CODEX_ACCESS_TOKEN` 都沒有設定；CI 沒有設定這兩個變數，這個測試在 CI 一定通過，要在設定了兩個變數的 shell 執行才看得出清除規則有沒有作用。2026-12-05 審查後另加一個自己建立前提的測試（函式內 export 兩個變數、呼叫 `clear_test_environment` 後確認都沒有設定），在 CI 也看得出清除規則有沒有作用（任務 6.4）。
- 名稱樣式的提醒：`LKAIChatProviderTests` 檢查每家的 `apiKeyEnvironmentName` 符合樣式，或在測試內的例外清單中（任務 6.2）。第二輪審查（三方都指出原本的 `^LKAI_[A-Z]+_API_KEY$` 比清除規則窄）後，樣式改成和 `run-tests.sh` 的清除規則相同的 `^LKAI_[A-Za-z0-9_]*_API_KEY$`，名稱中間有底線或數字（例如 `LKAI_AZURE_OPENAI_API_KEY`）時不再誤報；例外名稱除了 `run-tests.sh` 與兩份 spec，也要加進 `test-run-tests.sh` 兩個測試的變數清單（任務 7.1、7.3）。
- 目前的影響：`release.sh` 與替身 `lkai` 都不讀 `LKAI_CODEX_ACCESS_TOKEN`，不清掉也不會改變測試結果（2026-12-05 讀 `fakes/lkai` 與 `release.sh` 確認）。補上是讓規則、註解與實際一致；之後 `release.sh` 若讀它，測試也不會帶著開發者的 token 執行。
- 明列而不改用更寬的樣式（例如 `LKAI_*_ACCESS_TOKEN`）：目前只有一個例外，更寬的樣式會順帶清掉之後新增、但不是憑證的變數。bash 讀不到 `LKAIChatProvider`，沒辦法像 Swift 的行程測試那樣從 `allCases` 產生。
- 替代方案「不改，只在 `docs/adding-a-provider.md` 記下例外」：使用者選擇兩處都補。
- `docs/releasing.md` 沒有描述這條清除規則（2026-12-05 以 grep 確認），不用修改。

### 推送事件的替身工廠收進 LKAITestSupport

`LKAIMockHTTPClient` 新增 `package static func replaying(_ events: [LKAIServerSentEvent]) -> LKAIMockHTTPClient`：建立替身、把事件分框後推送，然後結束。Codex 的測試直接使用；三家的 `makeClient(events:)` 改成呼叫它，各自只剩建立 client 的一行。

- 第 7 章把這項交給下一家供應商的 change；Codex 的測試會是第四份同樣的三行。
- 依 expand → migrate → contract：先加工廠與它的測試，再改三家，每一步之後 `swift test` 都通過。

### 本 repo 的發版流程不接 codex

不改 `release.yml`、`release.sh` 與 repository secret，release-automation spec 中和發版流程有關的規則也不改；`docs/releasing.md` 3.5 的供應商表註明 codex 不用於本 repo 的發版。

- 偏離第 3 章「新增供應商時發版流程也要加金鑰」。理由見 Context 的使用者決定：官方文件要求公開 repo 不要使用 ChatGPT 登入。
- 有人把預設供應商設成 codex 時，`lkai` 在送出前以缺少憑證拒絕（本 repo 沒有 Codex 的 secret），發版在第一次呼叫 `lkai` 的步驟失敗，還沒有改任何東西（`docs/releasing.md` 4.1 的第一列，或需要補建 Release 時的「補建 Release」那一列）。

### 實際 API 測試以 gpt-6-luna 執行，token 從 auth.json 讀取

`LKOpenAICodexClientLiveTests` 與 `LKAICommandLiveTests` 的 codex 測試只在設定 `LKAI_CODEX_ACCESS_TOKEN` 時執行，模型 `gpt-6-luna`；owner 同意後由主對話以 `LKAI_CODEX_ACCESS_TOKEN="$(jq -r .tokens.access_token ~/.codex/auth.json)" swift test --filter <測試>` 執行，不存進 Keychain。

- token 每 10 天換一次，存進 Keychain 只會多一份要同步的複本；`~/.codex/auth.json` 本來就由 Codex CLI 維持最新。
- `gpt-6-luna` 是 Plus 方案可用的模型中最小的（模型清單實測），和 OpenAI 的實際 API 測試相同。
- 費用：用的是方案額度，不另外計費；每次執行送 2 個請求。

### 用量的快取 token 沿用 OpenAI 的口徑

Codex 的 `usage` 欄位與 OpenAI 相同，`LKOpenAIStreamState` 的換算照用：`inputTokens` 是 `input_tokens`、`cachedInputTokens` 是 `input_tokens_details.cached_tokens`，依 OpenAI 的口徑視為 `input_tokens` 已含快取。

- 四次快取測試都是 0（Context），口徑沒有驗證。`lkai` 每次只送一個請求，快取命中的機會很低；錯了只影響 `cachedInputTokens` 的解讀，不影響回答。封存時在第 4 章標為「未驗證」。

## Implementation Contract

**`LKOpenAICodexClient`**（`Sources/LKAIOpenAI/LKOpenAICodexClient.swift`）

- 宣告：`package struct LKOpenAICodexClient`，遵循 `LKAIChatClientProtocol`、`LKAIServerSentEventChatStreaming`、`CustomStringConvertible`、`CustomDebugStringConvertible`、`CustomReflectable`；沒有任何 `public` 成員。
- 建立：
  - `package init(accessToken: String, urlSession: URLSession)`：以 `LKAIHTTPClient(session:)` 呼叫下一個 init。
  - `package init(accessToken: String, httpClient: any LKAIHTTPClientProtocol)`：以 `LKAIAPIKey` 保存 token，以 `LKOpenAICodexAccessToken` 讀出帳號 ID 並保存。
- `package func stream(_ request: LKAIChatRequest) -> LKAIChatStream` 只寫 `makeStream(for: request)`；`invoke(_:)` 用 `LKAIChatClientProtocol` 的預設實作。
- `makeURLRequest(for:)`：`POST https://chatgpt.com/backend-api/codex/responses`；標頭 `Authorization: Bearer <token>`、`content-type: application/json`，有帳號 ID 時加 `chatgpt-account-id: <帳號 ID>`，沒有其他標頭；內容是 `LKOpenAIResponsesRequestBody.encodedData(for:shouldStoreResponses: false)`。網址無法建立或編碼失敗時丟 `.invalidRequest`。
- `httpError(statusCode:headers:body:)`：依決策「HTTP 錯誤先判斷方案用量，再套 OpenAI 的規則，最後處理只有 detail 的格式」的四步。
- `makeEventMapper()`：`LKOpenAIStreamState()`。
- 描述：`description` 與 `debugDescription` 都是 `LKOpenAICodexClient()`；`customMirror` 沒有子項目。三者都不含 token 與帳號 ID。

**`LKOpenAICodexAccessToken`**（`Sources/LKAIOpenAI/LKOpenAICodexAccessToken.swift`）

- `package struct LKOpenAICodexAccessToken: Sendable`，`package init(_ token: LKAIAPIKey)`，`package let expiration: Date?`、`let accountID: String?`（internal，只有 `LKOpenAICodexClient` 讀；任務 2.1 以 `package` 完成，任務 8.2 縮小）。
- 讀取：以 `.` 分成三段時取第二段，base64url 解碼（`-` 換 `+`、`_` 換 `/`、補 `=` 到 4 的倍數），經 `LKAISnakeCaseJSON` 解碼；`exp` 是 JSON 數字時換成 `Date(timeIntervalSince1970:)`；`https://api.openai.com/auth` 是物件、其中 `chatgpt_account_id` 是字串時取它。任何一步失敗，對應的值為 nil，不丟出錯誤。
- 描述：`description`、`debugDescription` 是 `LKOpenAICodexAccessToken(redacted)`，`customMirror` 沒有子項目。

**`LKOpenAICodexErrorBody`**（`Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift`）

- internal 的 `Decodable`，只有 `let detail: String`；`init?(text:)` 經 `LKAISnakeCaseJSON` 解碼，失敗時為 nil（失敗可忽略，因為會改用預設分類）。

**`LKOpenAIResponsesRequestBody`**

- 新增 internal 的 `static func encodedData(for request: LKAIChatRequest, shouldStoreResponses: Bool) throws(LKAIError) -> Data`，內容與錯誤和原本 `LKOpenAIClient.encodeBody(for:)` 相同；`LKOpenAIClient` 改呼叫它，原本的 private 方法刪除。

**`LKAIMockHTTPClient.replaying(_:)`**（`Sources/LKAITestSupport/LKAIMockHTTPClient.swift`）

- `package static func replaying(_ events: [LKAIServerSentEvent]) -> LKAIMockHTTPClient`：建立替身，`yield(lines: LKAIServerSentEventTestSupport.lines(of: events))`，`finish()`，回傳替身。

**`lkai`**

- `LKAIChatProvider` 新增 `case codex`（`rawValue` 為 `codex`，排在 `google` 之後）；`apiKeyEnvironmentName` 回傳 `LKAI_CODEX_ACCESS_TOKEN`；`makeClient(apiKey:urlSession:)` 回傳 `LKOpenAICodexClient(accessToken: apiKey, urlSession: urlSession)`。
- `LKAIChatInputError` 新增 `case expiredCodexAccessToken(expiration: Date)`；訊息的 String Catalog key 是 `error.cli.expiredCodexAccessToken`，en 與 zh-Hant 都寫出到期時間（`Date.ISO8601FormatStyle()` 的格式）、`LKAI_CODEX_ACCESS_TOKEN` 與更新方式。
- `LKAIChatProvider` 新增 `func validateCredential(_ credential: LKAIAPIKey, now: Date) throws(LKAIChatInputError)`，以窮舉的 `switch self` 實作：`anthropic`、`openai`、`google` 直接返回；`codex` 在 `LKOpenAICodexAccessToken(credential).expiration` 不是 nil 且不晚於 `now` 時丟出 `.expiredCodexAccessToken(expiration:)`。`LKAIChatInput.init` 在解析出憑證之後呼叫 `provider.validateCredential(resolvedAPIKey, now: Date())`，這是第 11 條規則，見決策「lkai 在送出前拒絕已過期的 access token」。
- `cli.help.discussion` 在環境變數清單之後加一句，en：`For codex, the value is the access token: tokens.access_token in the auth.json of Codex.`，zh-Hant：`codex 的值是 access token，也就是 Codex 的 auth.json 中的 tokens.access_token。`
- `lkai` 沒有新增讀取 `unredactedValue` 的位置。

**`LKAIAPIKey` 的註解**（`Sources/LKAICore/Networking/LKAIAPIKey.swift`）

- 型別說明的 `- Note: 只有三種用途可以讀 unredactedValue…` 與 `unredactedValue` 的 doc comment，改成四種用途，第四種是「讀出憑證內含、本身不是密鑰的資訊（例如 JWT 的 claims）；不保留原始值，也不保留它的片段」（任務 6.1 先寫成「讀出憑證內容中的資訊（例如 JWT 的 claims），只保留讀出的值」，任務 7.2 收窄），不點名任何供應商的型別。只改 `///` 行。

**`LKAIError.defaultInvalidRequest(httpStatusCode:message:)`**（`Sources/LKAICore/Chat/LKAIError.swift`）

- `package static func defaultInvalidRequest(httpStatusCode: Int, message: String?) -> LKAIError?`，放在 `init(httpStatusCode:retryAfter:)` 之後；`LKAIError(httpStatusCode: httpStatusCode, retryAfter: nil)` 是 `.invalidRequest` 時回傳 `.invalidRequest(message: message)`，其餘為 nil。`init(httpStatusCode:retryAfter:)` 不變。
- 呼叫端：`LKOpenAIErrorBody.Detail.httpError(statusCode:)` 與 `LKGeminiErrorBody` 的 `httpError(statusCode:)` 在拒答與額度之後回傳 `.defaultInvalidRequest(httpStatusCode: statusCode, message: message)`；`LKOpenAICodexClient.httpError(statusCode:headers:body:)` 的第 3 步回傳它帶 `codexBody.detail` 的結果。三處的 `- Returns:`、`- Note:` 把「401、402、403、429 以外的 4xx」改成「預設分類歸為無效請求的狀態碼」。

**失敗模式**

| 情況 | 結果 |
| --- | --- |
| 沒有 `--apiKey` 也沒有 `LKAI_CODEX_ACCESS_TOKEN` | 輸入錯誤（第 10 條），訊息寫出 `--apiKey` 與 `LKAI_CODEX_ACCESS_TOKEN`，退出碼 64 |
| access token 的 `exp` 已過 | 輸入錯誤（第 11 條），訊息寫出到期時間與 `LKAI_CODEX_ACCESS_TOKEN`，退出碼 64，不送出請求 |
| token 不是 JWT、讀不到 `exp` | 不檢查到期，照常送出；服務回 401 時是 `.invalidAPIKey`，退出碼 1 |
| `store` 被拒、模型不支援、`max_output_tokens` 低於 16 | `.invalidRequest` 帶服務的訊息，退出碼 1 |
| 方案用量用完（`usage_limit_reached`、`usage_not_included`） | `.quotaExceeded`，退出碼 1 |
| 端點被修改或封鎖 | 依狀態碼分類的錯誤，退出碼 1；不影響其他供應商 |

**驗收方式**

- `swift test` 全部通過，包含 codex-provider 與 cli-chat 每個情境的測試，測試上方標 `// spectra-scenario: codex-provider / <情境>`、`// spectra-scenario: cli-chat / <情境>`。
- `grep -rn 'public' Sources/LKAIOpenAI/LKOpenAICodex*.swift | grep -v '///'` 沒有結果。
- `grep -rn 'unredactedValue' Sources | grep -v '///'` 的結果是原本的位置，加上 `LKOpenAICodexClient.swift` 的 `makeURLRequest(for:)` 與 `LKOpenAICodexAccessToken.swift` 的 init；`grep -rn 'let apiKey: String\|let accessToken: String' Sources` 沒有結果。
- owner 同意後，主對話以 `auth.json` 的 access token 執行 `LKOpenAICodexClientLiveTests` 與 `LKAICommandLiveTests` 的 codex 測試，兩者通過。
- 改了 String Catalog 之後，說明以 `COLUMNS=80` 與兩種語言產生時都含 `tokens.access_token`。
- `bash .github/scripts/release/tests/run-tests.sh` 通過；在設定了 `LKAI_OPENAI_API_KEY=stale-value` 與 `LKAI_CODEX_ACCESS_TOKEN=stale-value` 的 shell 執行也通過；`actionlint` 與 `shellcheck -x -s bash` 沒有問題。
- `ci.yml` 沒有定義 `LKAI_*_API_KEY` 與 `LKAI_CODEX_ACCESS_TOKEN`，也沒有引用 repository secret（`LKAI_VERSION`、`LKAI_PATH` 是 setup action 的輸出，不是憑證）；`git diff .github/workflows/ci.yml` 只有註解行。
- `grep -rn 'case 401, 402, 403, 429' Sources` 沒有結果；openai-provider、gemini-provider 既有錯誤測試的名稱、期望值與測試數不變。

**範圍**

- 範圍內：上面列的型別與 `lkai` 的修改、它們的測試、`LKAIMockHTTPClient.replaying(_:)` 與三家 `makeClient(events:)` 的改寫、`LKAICommandTestSupport` 的環境變數規則、`run-tests.sh` 的清除規則與註解、新增的 `test-run-tests.sh`、`ci.yml` 的一行註解、`LKAIAPIKey.swift` 的兩段註解、`LKAIError.defaultInvalidRequest(httpStatusCode:message:)` 與它的測試、`LKOpenAIErrorBody` 與 `LKGeminiErrorBody` 改呼叫它、openai-provider 與 gemini-provider spec「Error mapping」中 4xx 帶訊息的那一句、`docs/adding-a-provider.md`、`docs/releasing.md`、`README.md`、`AGENTS.md`；以及 2026-12-05 verify 與 review 之後的審查修正（任務 6.1 到 6.6）：函式改名、`LKAIAPIKey` 註解改成類別、`LKAIChatProvider.validateCredential(_:now:)`、補測試缺口與文件的錯誤；以及第二輪審查修正（任務 7.1 到 7.4）：`validateCredential(_:now:)` 的測試補一列、命名樣式對齊 `run-tests.sh`、`LKAICommandTests` 補兩列、`LKAIChatProvider` 與測試說明、`LKAIAPIKey` 與 `LKAIOpenAI` 四個共用型別的註解、`test-run-tests.sh` 的檔頭、`docs/adding-a-provider.md`、`AGENTS.md` 與 `docs/releasing.md` 5.2；以及第三輪審查修正（任務 8.1 到 8.5）：codex-provider「access tokens」範例表與 `LKOpenAICodexAccessTokenTests` 各加一列、`LKOpenAICodexAccessToken.accountID` 改成 internal、`LKAIChatProvider` 的兩段說明、`docs/adding-a-provider.md` 與 `AGENTS.md`。
- 範圍外：見 Non-Goals；另外 openai-provider 與 gemini-provider spec 只改「Error mapping」中 4xx 帶訊息的那一句（行為不變），不修改 lkai-setup-action、package-distribution、chat-client、anthropic-provider 的 spec，也不修改 Anthropic 與 Gemini 其他的程式；continuous-integration 與 release-automation 只改決策「CI 與發版 script 測試的憑證規則補上 LKAI_CODEX_ACCESS_TOKEN」中的兩條 requirement。

## Risks / Trade-offs

- [Codex 的 `backend-api` 沒有公開文件，OpenAI 可能修改格式或封鎖非 Codex CLI 的呼叫] → 影響只限 `--provider codex`；失敗時 `lkai` 以退出碼 1 結束、印出服務的錯誤。換用其他供應商即可繼續。實際 API 測試可以快速確認端點是否仍可用。
- [OpenAI 給第三方的官方路線是「Sign in with ChatGPT」，文件要求第三方不要呼叫 `backend-api`；以 Codex CLI 的 token 呼叫屬於沒有明文允許的用法] → 使用者在 2026-12-05 知情後選擇；`lkai` 不冒用 Codex CLI 的身分標頭。若 OpenAI 明確禁止，移除 `codex` 這個值即可，不影響其他供應商。
- [access token 最多約 10 天就過期，CI 的 secret 要手動更新] → 過期時 `lkai` 在送出前失敗並寫出更新方式；`README.md` 寫明更新的指令（`jq -r .tokens.access_token ~/.codex/auth.json | gh secret set LKAI_CODEX_ACCESS_TOKEN`），`docs/releasing.md` 註明本 repo 不建立這個 secret。
- [開發機上的 Codex CLI 更新 token 後，CI 那份舊的 access token 是否在 `exp` 之前就失效，沒有驗證] → 失效時服務回 401、`lkai` 回報金鑰無效；重新放入最新的 access token。遇到時記回 `docs/adding-a-provider.md`。
- [從 GitHub-hosted runner 呼叫 `chatgpt.com` 是否被擋，沒有驗證] → 本 repo 是公開 repo，不能在這裡驗證；見 Open Questions。
- [CI 與開發者自己使用 Codex 共用方案的 7 天額度] → 用完時回報 `.quotaExceeded`；`README.md` 註明額度共用。
- [`usage_limit_reached`、`usage_not_included` 的格式只依原始碼] → 形狀不符時 429 落到預設分類成為 `.rateLimited`，CI 仍然失敗。
- [access token 外洩時，持有者可以在效期內以使用者的 ChatGPT 帳號呼叫 Codex] → secret 只放 access token、不放 refresh token；`lkai` 在 `Error:`、`Details:` 行遮蔽使用中的 token；只在私有 repo 使用。
- [`LKOpenAICodexAccessToken` 讀取寬鬆，token 格式改變時到期檢查會無聲地跳過] → 跳過時服務仍會以 401 拒絕過期的 token，只是訊息變成金鑰無效。

## Open Questions

- 從 GitHub-hosted runner 呼叫 Codex 的端點會不會被擋：本 change 無法在公開 repo 驗證。使用者第一次在私有 repo 的 CI 使用時確認，結果記回 `docs/adding-a-provider.md` 第 4 章的 Codex 一欄；被擋時改用 self-hosted runner。
