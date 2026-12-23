## Context

這個 change 處理 `docs/adding-a-provider.md` 第 7 章留給之後的四列：Swift 版的 `api_key_spend_limit_exceeded`、Swift 版的巢狀 `error` 事件與串流中的 `context_length_exceeded`、Gemini 的 Google 通用格式要不要保留 `message`，以及服務在錯誤訊息中回顯金鑰。

2026-12-23 查證的依據：

- **巢狀的 `error` 事件**：microsoft/FreeHand issue #764、vercel/ai issue #21360 與 maccavelli/go-llmprovider-sdk issue #14 各有實際收到的內容。第三個直接呼叫 `https://api.openai.com/v1/responses`，HTTP 200 之後先送巢狀的 `error` 事件，再送 `response.failed`。它的 `response.error` 也帶 `type`，和 API reference 只寫 `code` 與 `message` 不同。
- **官方 Codex CLI**（`openai/codex` 的 `codex-rs/codex-api/src/error.rs`，`parse_terminal_provider_error`）：`error` 事件讀的是巢狀的 `error` 物件；`api_key_spend_limit_exceeded` 是花費上限，HTTP 429 與串流都適用；`context_length_exceeded` 是輸入過長。
- **Google 的錯誤規範**（AIP-193）：`error.message` 是給開發者看的英文除錯文字。規範沒有說它會不會含有使用者資料或金鑰。
- Gemini 的錯誤代碼頁有 `failed_precondition`（400，前提不成立，例如沒有開啟計費）。以 Google 通用格式收到時，兩版現在都不保留說明。

服務會不會真的在 400 或串流錯誤中回顯金鑰，沒有實例；403 有：Google 在金鑰被停用時的 `error.message` 直接帶著金鑰（discuss.ai.google.dev 第 108467 則討論），兩版的 403 都不保留文字。實測的金鑰錯誤都是 401，或 Google 通用格式的 `API_KEY_INVALID`，兩者都不保留文字。

限制：

- `LKOpenAIErrorBody`、`LKOpenAIStreamEvent`、`LKOpenAIStreamState` 由 `LKOpenAICodexClient` 共用，改了就影響 Codex（`docs/adding-a-provider.md` 第 3 章「沿用那一家的實作」的反向義務）。
- 供應商的 change 在 `LKAICore` 新增 `package` 成員要符合第 3 章「判斷準則」的三個條件：不改公開 API、內容是各家共用的規則、第 7 章已記下觸發條件而且成立。遮蔽金鑰三個都符合。

## Goals / Non-Goals

**Goals:**

- 同一份 OpenAI 錯誤，兩版得到相同的種類；重試不會成功的錯誤（政策、額度、無效請求）在串流中也不會被當成可以重試。
- 金鑰不出現在任何供應商回報的任何錯誤，新增供應商時不用記得這件事。
- 開發者看得到 Gemini 400 的原因。

**Non-Goals:**

- 不遮蔽金鑰以外的敏感資料，也不遮蔽服務自己打碼過的片段（例如 `sk-proj-***abcd`）。client 只認得自己完整的金鑰。
- 不改 `.transport` 的 `underlying`（Kotlin 的 `cause`）：它是系統的網路錯誤，不是服務的文字。Swift 版要不要在送出前檢查金鑰的字元，仍留在第 7 章。
- 不遮蔽回答的文字：那是模型的輸出，改寫它會破壞內容。
- Codex 的帳號 ID 維持只在 401 保證不出現：它不是密鑰，也不是 `LKAIAPIKey`。
- 不加 Codex CLI 認得的其他代碼（例如 `content_policy_violation`、`inference_hook_denied`）。它們現在是不可重試的 `.invalidResponse`，說明帶著代碼與訊息，不會造成重試。上面第三個來源收到的 `subscription_sharing_usage_limit_exceeded`（ChatGPT 方案的用量用完）也一樣：它只在以方案的 token 呼叫 `api.openai.com` 時出現，`LKOpenAIClient` 用的是 API 金鑰。
- Codex 的串流不以 `type` 判斷 `usage_limit_reached` 與 `usage_not_included`：沿用 `fix-codex-review-findings`「Codex 串流中的 usage_not_included 回報額度用完」的範圍，Codex CLI 的串流也只看 `code`。
- 不讀 Google 通用格式 `details` 的其他內容，也不把 `status` 放進訊息。
- 不改 Swift 版 `Response` 一律解碼 `error`、`usage` 的做法，仍留在第 7 章。

## Decisions

### error 事件有 error 物件時只讀它，沒有時讀最外層

`LKOpenAIStreamEvent` 遇到 `type` 是 `error` 時，先試著解出 `error` 物件：是物件就用它建立 `LKOpenAIErrorBody.Detail`，是 null 或沒有就照原本的方式從最外層解。`error` 是其他型別，或物件裡的 `type`、`code`、`message` 型別不對時，事件無法解碼，回報 `.invalidResponse`。做法與 Kotlin 版相同，兩版的範例表也相同。

有 `error` 物件時不讀最外層的 `code` 與 `message`：兩處都有值時，巢狀物件才是完整的錯誤。

否決：以巢狀物件為主、缺少的欄位從最外層補。沒有看過這種混合的回應，補了反而多一種要說明的情況。

### type 是 insufficient_quota 一律算額度用完

`Detail.isQuotaExhausted` 改成同時看 `code` 與 `type`，HTTP、巢狀的 `error` 物件、`response.error` 三處共用一條規則，不再由 HTTP 那一處另外判斷。平的 `error` 事件最外層的 `type` 固定是 `error`，不會誤判。政策代碼仍然優先。

Kotlin 版的 `response.error` 原本不讀 `type`，理由是 API reference 沒有這個欄位。新的依據顯示實際會送，所以一起改成讀它，兩版才會一致。Kotlin 版維持寬鬆：`response.error` 的 `type` 不是字串時略過，照 `code` 分類。Swift 版會先解碼這個欄位，型別不符時是 `.invalidResponse`，這是兩版原本就有的差異，寫在 `kotlin/README.md`「用不到的欄位」。

### 沒有代碼、type 是 invalid_request_error 時是無效請求

巢狀的 `error` 物件與 `response.error` 沒有 `code`、`type` 是 `invalid_request_error` 時，回報帶訊息的 `.invalidRequest`，不再是可重試的 500。同一個物件以 HTTP 400 收到時就是這個結果，openai-provider 的 HTTP 範例表有這一列。

有代碼但不認得時仍是 `.invalidResponse`：說明會帶著代碼，開發者看得到，也不會重試。其他 `type` 沒有代碼時維持 500，收到的實例是 `server_error` 與 `service_unavailable_error`，重試有意義。

（審查後加入，2026-12-23。）

### 遮蔽金鑰放在共同流程，供應商只提供自己的憑證

`LKAIServerSentEventChatStreaming` 新增第五個要求：憑證（Swift 是 `credential: LKAIAPIKey`，Kotlin 是 `apiKey: LKAIApiKey`）。`makeStream` 在交出任何錯誤之前，把 `.invalidRequest` 的訊息、`.refused` 的原因與 `.invalidResponse` 的說明中的憑證換成 `[REDACTED]`，其他種類原樣交出。HTTP 錯誤、串流錯誤與請求檢查的錯誤都經過同一處。

- 要求寫在 protocol 上，新的供應商沒有提供時編譯失敗。
- 換掉文字的方法寫在金鑰的包裝型別裡（Swift 的 `LKAIAPIKey`、Kotlin 的 `LKAIApiKey`），讀原始金鑰的地方不增加。`lkai` 的 `LKAIChatRunner` 改用同一個方法，少一處讀 `unredactedValue`。
- `lkai` 自己的遮蔽保留：它的輸入是任何 `LKAIChatClientProtocol`，不一定經過共同流程。
- 憑證是空字串時不換，否則每個位置都會插入 `[REDACTED]`。
- Swift 版比對前先去掉憑證前後的空白與換行：HTTP 標頭的值不含它們，服務回報的是去掉之後的金鑰；去掉後是空的就不換。Kotlin 版在送出前就拒絕前後有空白的金鑰，不會有服務回報它，所以不用去掉；但請求的檢查更早執行，它的錯誤也經過遮蔽，所以只有空白的金鑰同樣不換。
- 以逐字元（literal）比對，不用 `Character` 比對：金鑰後面緊接著組合字元時，`Character` 比對會找不到金鑰。
- Kotlin 版只在文字真的含有金鑰時建立新的例外，其他情況丟出原本的物件，保留 stack trace。

否決：

- 各家的 `httpError` 與 mapper 自己遮蔽：每家的每條錯誤路徑都要記得呼叫，之後新增路徑或供應商時容易漏。
- 不保留服務的文字：開發者會失去除錯的依據，第 3 項正是這個問題。
- 在 `LKAIError` 的描述遮蔽：公開 enum 的 associated value 是 App 直接讀的，描述遮了，值還在。

### Gemini 的 Google 通用格式保留 message

`details` 有 `API_KEY_INVALID` 時仍是金鑰無效；其餘以預設分類歸為無效請求的狀態碼，帶上 `error.message`，做法和 Interactions 格式相同（Swift 是 `LKAIError.defaultInvalidRequest(httpStatusCode:message:)`，Kotlin 是 `LKAIDefaultHttpError.invalidRequest`）。401、403、429 與 5xx 仍走預設分類，不帶文字。

這一項以遮蔽金鑰為前提，任務順序也照這個相依關係。

Kotlin 版的 `message` 不是字串時當成沒有訊息，不影響 `API_KEY_INVALID` 的判斷；Swift 版的 `message` 型別不符時整份內容不算這個格式，改用預設分類，和現在相同。

## Implementation Contract

**行為**（兩版相同，括號內是 Kotlin 的名稱）

| 情況 | 現在 | 完成後 |
| --- | --- | --- |
| 巢狀 `error` 事件，額度代碼或 `type` 是 `insufficient_quota` | Swift：500，可重試 | `.quotaExceeded` |
| 巢狀 `error` 事件，政策代碼 | Swift：500，可重試 | `.refused`，原因是代碼 |
| `response.error` 沒有代碼、`type` 是 `insufficient_quota` | 500，可重試（兩版） | `.quotaExceeded`（`QuotaExceeded`） |
| 巢狀 `error` 事件與 `response.error` 沒有代碼、`type` 是 `invalid_request_error` | 500，可重試（兩版） | `.invalidRequest`，帶訊息 |
| `api_key_spend_limit_exceeded`，HTTP 429 與串流 | Swift：`.rateLimited` 或 `.invalidResponse` | `.quotaExceeded` |
| 串流中的 `context_length_exceeded` | Swift：`.invalidResponse` | `.invalidRequest`，帶訊息 |
| Google 通用格式的 400，沒有 `API_KEY_INVALID` | 沒有訊息（兩版） | 帶 `error.message` |
| 服務的文字含有 client 的憑證 | 原樣交出（兩版） | 換成 `[REDACTED]` |

**介面**

- Swift：`package protocol LKAIServerSentEventChatStreaming` 新增 `var credential: LKAIAPIKey { get }`；`LKAIAPIKey` 新增 `package func redactingKey(in text: String) -> String`；`LKAIError` 新增 internal 的 `func redacting(_ credential: LKAIAPIKey) -> LKAIError`。公開 API 不變。
- Kotlin：internal 的 `LKAIServerSentEventChatStreaming` 新增 `val apiKey: LKAIApiKey`；`LKAIApiKey` 新增 `fun redactIn(text: String): String`；`LKAIServerSentEventChatStreaming.kt` 中的 private 函式 `redact(error: LKAIException, apiKey: LKAIApiKey): LKAIException`；`LKAIJsonObjectReader` 新增 `fun stringOrNull(key: String): String?`，讀 `response.error` 的 `type`。公開 API 不變。

**失敗的情況**：無法解碼的事件仍是 `.invalidResponse`，說明一樣經過遮蔽。

**驗收**：specs 的範例表各有測試；`swift test`、發版 script 的測試與 `./gradlew check :lkaikit:compileKotlinIosArm64` 通過；兩版的實際 API 測試通過，輸出不含金鑰。

**範圍內**：proposal 列出的程式、七份 spec、`docs/adding-a-provider.md`（第 3、4、5、7 章）、`kotlin/README.md`（兩版的差異與移植基準）、`AGENTS.md`（共同流程的要求）。

**範圍外**：版號與 CHANGELOG（由發版流程處理）、`.github/`、`Package.swift`、cli-chat spec（`lkai` 的輸出不變）。

## Risks / Trade-offs

- [App 依 `.invalidRequest(message: nil)` 判斷 Gemini 的錯誤] → 沒有訊息從來不是約定，spec 說 `message` 是給開發者看的文字；影響限於顯示或記錄它的地方。
- [服務在訊息中只放金鑰的一部分，或編碼過的金鑰] → 認不出來，列為 Non-Goal；401 與 `API_KEY_INVALID` 仍不保留文字。
- [金鑰很短時會換掉一般文字] → 三家的金鑰都遠長於一般單字，只有測試會用短的金鑰。
- [Codex 的行為跟著改] → codex-provider spec 補上巢狀格式的範例，並以實際的 token 重跑 `LKOpenAICodexClientLiveTests`。發版的 fallback 只看 `lkai` 的退出碼，對話失敗一律是 1，不受影響。
