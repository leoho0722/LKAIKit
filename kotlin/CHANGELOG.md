# LKAIKit（Kotlin）的版本紀錄

發佈到 Maven Central 的 `io.github.leoho0722:lkaikit` 每一版的變更，新的在上面。發佈日期以 `kmp-<版號>` tag 為準。破壞公開 API 或提高取用端最低需求的變更標明「**破壞性**」；升版時條目由發版流程自動加上，內容和 GitHub Release 相同；自己指定版號時要在同一個 PR 先寫好，見 `README.md` 的「發佈」。

## 0.1.3

### 新功能

- `LKAnthropicClient` 新增 `LKAnthropicClient.withAccessToken(accessToken, engine)`，可以用 access token 建立 client，例如以 Workload Identity Federation 換到的短效 token。請求會以 `Authorization: Bearer` 標頭送出憑證；以原本的建構子 `LKAnthropicClient(apiKey, engine)` 建立時，金鑰仍然放在 `x-api-key` 標頭，既有用法不用修改。
- 以 access token 建立的 client 不會換新 token，也不檢查到期時間。App 要在 token 過期前換新，並重新建立 client。token 的字元限制與 API 金鑰相同：每個字元都必須是可見的 ASCII（U+0021 到 U+007E），不符合時會在送出請求前丟出 `LKAIException.InvalidApiKey`。
- 服務拒絕 access token 時（例如已過期或已撤銷），丟出的例外和 API 金鑰無效時一樣是 `LKAIException.InvalidApiKey`。若用的是短效 token，換新 token 並重新建立 client 後可能就會成功。若丟出的是 `LKAIException.PermissionDenied`，以同樣的設定換新 token 也不會成功。

### 其他

- 補充 `LKAIException.PermissionDenied` 的 KDoc：使用 Gemini 時，沒帶 API 金鑰或金鑰是空字串，也會是這一種例外。
- README 的安裝範例更新為 0.1.2，並更正 CHANGELOG 中 0.1.2 的版本紀錄。

## 0.1.2

### 修正

- 服務在錯誤訊息中回顯 API 金鑰時，錯誤文字中的金鑰會換成 `[REDACTED]`，避免 App 把錯誤寫進 log 時洩漏金鑰。受影響的欄位包括 `LKAIException.InvalidRequest` 的 `developerMessage`、`LKAIException.Refused` 的 `detail` 與 `LKAIException.InvalidResponse` 的 `reason`。回答的文字不受影響，金鑰是空字串或只有空白時也不會改動錯誤文字。
- Gemini 以 Google 通用格式回應 HTTP 錯誤（例如 400），且不是金鑰無效時，`LKAIException.InvalidRequest` 的 `developerMessage` 現在會帶入服務回應的 `error.message`，不再遺失錯誤說明。
- OpenAI 串流中的 `error` 事件或 `response.failed` 沒有錯誤代碼、但類型是 `invalid_request_error` 時，現在會拋出 `LKAIException.InvalidRequest` 並帶有服務的錯誤訊息，不再被當成可重試的服務錯誤。
- OpenAI 的 `response.failed` 沒有錯誤代碼、但類型是 `insufficient_quota` 時，現在會拋出 `LKAIException.QuotaExceeded`，不再被當成可重試的服務錯誤。

### 其他

- README 的安裝範例版號更新為 0.1.1。
- 新增金鑰遮蔽的測試，並補充 Gemini 與 OpenAI 錯誤分類的測試。

## 0.1.1

### 新功能

- 新增 `LKOpenAIClient`，透過 OpenAI Responses API（`https://api.openai.com/v1/responses`）以串流取得回答，實作 `LKAIChatClient`。
  - 建構時傳入 API 金鑰與 App 自行管理的 Ktor `HttpClientEngine`。
  - 可用 `shouldStoreResponses` 設定是否讓 OpenAI 保存回應，預設不保存。
  - `LKAIChatRequest.effort` 會以 `reasoning.effort` 送出。
- `LKOpenAIClient` 將 OpenAI 回報的錯誤分類為 `LKAIException`，HTTP 錯誤回應與串流中的錯誤都適用：
  - 使用政策擋下時為 `Refused`。
  - 額度或花費上限用完時為 `QuotaExceeded`。
  - 速率限制為 `RateLimited`，伺服器忙碌或錯誤為 `ServiceUnavailable`。
  - 無效的提示或超過 context 長度時為 `InvalidRequest`。
  - 串流中的 `error` 事件，巢狀與平的兩種格式都能讀取。
- `LKOpenAIClient` 的結束與拒答處理：
  - 模型拒答（含 `content_filter`）時丟出 `LKAIException.Refused`。它的 `detail` 可能是模型寫的拒答文字，可能引用使用者的內容，寫進 log 前請留意。
  - 回答因輸出上限被截斷時，結束原因為 `LKAIFinishReason.MAX_OUTPUT_TOKENS`。
  - 完成時回報用量，包括快取輸入與推理 token，以及實際回應的模型。
- 新增 `LKGeminiClient`，透過 Google Gemini Interactions API `v1`（`https://generativelanguage.googleapis.com/v1/interactions`）以串流取得回答，實作 `LKAIChatClient`。
  - 金鑰放在 `x-goog-api-key` 標頭。
  - 同樣支援 `shouldStoreResponses`，預設不保存。
  - `effort` 以 `thinking_level` 送出。
  - 只交出回答步驟的文字。
  - 用量的輸出 token 數包含思考 token。
  - 互動狀態為 `incomplete` 時，結束原因為 `MAX_OUTPUT_TOKENS`。
- `LKGeminiClient` 將 Gemini 回報的錯誤分類為 `LKAIException`：
  - 安全或內容封鎖類代碼為 `Refused`，額度或付款問題為 `QuotaExceeded`。
  - 串流中的速率限制、服務錯誤、驗證與權限錯誤會分別對應 `RateLimited`、`ServiceUnavailable`、`InvalidApiKey`、`PermissionDenied`。
  - 金鑰無效時（Google 通用錯誤格式的 `API_KEY_INVALID`，狀態碼為 400），會回報 `InvalidApiKey`。
- 兩個新 client 的共同行為：
  - 金鑰只保存在記憶體，不會出現在網址、`toString()` 或錯誤訊息中。
  - 金鑰含不可見或非 ASCII 字元時，收集時丟出 `InvalidApiKey`，不送出請求。
  - 不跟隨轉址，回應 3xx 時以 `InvalidResponse` 失敗。
  - OkHttp engine 預設的讀取逾時只有 10 秒，模型思考較久時會以 `Transport` 失敗，建議調長，例如 60 秒。

### 其他

- `LKAIEffort` 的 KDoc 補充各供應商接受的等級。要在切換供應商時保留等級，建議選 `LOW`、`MEDIUM` 或 `HIGH`；三家都實測接受的只有 `LOW`。
- `LKAIFinishReason` 的 KDoc 補充各供應商的差異：
  - OpenAI 與 Gemini 在生成途中塞滿 context window 時也回報 `MAX_OUTPUT_TOKENS`，這時調高輸出上限不一定有用。
  - 目前只有 Anthropic 會回報 `CONTEXT_WINDOW_EXCEEDED`。
- README 與 Maven 套件描述改為涵蓋 Anthropic、OpenAI 與 Google Gemini，並修正平台專屬測試與轉址的說明。
- 測試方面：
  - 新增 OpenAI 與 Gemini 的請求、串流、錯誤測試，以及呼叫實際 API 的測試。
  - 共同流程的測試改用假供應商。
  - 新增檢查供應商套件彼此不互相依賴的測試。
- 建置設定方面：
  - 實際 API 測試的金鑰改以 `LKAI_<供應商>_API_KEY` 的名稱規則判斷，新增供應商時不必修改建置設定。
  - 依賴方向的測試會在任何主程式原始檔變更時重跑。

## 0.1.0

第一版，移植自 Swift 版 `0.3.1` 的共同流程與 Anthropic。

- `LKAnthropicClient(apiKey, engine)`：`stream` 回傳冷的 `Flow`，依序交出 `TextDelta` 與一次 `Finished`；`invoke` 彙整成 `LKAIChatResponse`。HTTP 層是 App 傳入的 Ktor `HttpClientEngine`。
- 錯誤一律是 `LKAIException`，種類對應 Swift 版的 `LKAIError`；取消收集時 `CancellationException` 原樣傳遞。
- target：Android（minSdk 31）、JVM 17、`iosArm64`、`iosSimulatorArm64`。取用端需要 Kotlin 2.5.0 以上。
