## Why

Kotlin 版 LKAIKit（`io.github.leoho0722:lkaikit` 0.1.0）只有 Anthropic，Android 與 KMP 專案要用 OpenAI 或 Gemini 時沒有 client 可用，Swift 版則三家都有。Kotlin 版的共同流程（請求檢查、送出、錯誤分類、SSE 解析）已經和供應商分開，現在補上這兩家，App 換供應商時只要換 client。對應 issue #20（OpenAI）與 #21（Gemini）。

## What Changes

- 新增 `io.github.leoho0722.lkaikit.openai.LKOpenAIClient`：以 OpenAI Responses API（`POST https://api.openai.com/v1/responses`）串流回答，行為移植自 Swift 版的 `LKOpenAIClient`。
- 新增 `io.github.leoho0722.lkaikit.gemini.LKGeminiClient`：以 Gemini Interactions API v1（`POST https://generativelanguage.googleapis.com/v1/interactions`）串流回答，行為移植自 Swift 版的 `LKGeminiClient`。
- 兩個 client 都實作 `LKAIChatClient`，建構子是 `(apiKey, engine, shouldStoreResponses = false)`；預設不讓服務保存回應，App 建立 client 時可以開啟。
- 處理 issue #20 列出的、隨第二家供應商一起做的共用事項：
  - 所有 client 都相同的規則（每次收集各用一個 `HttpClient`、不跟隨轉址、錯誤內容最多讀 65,536 位元組、切行與 UTF-8 與 SSE 解析）從 `kotlin-anthropic-provider` spec 移到 `kotlin-chat-client` spec，行為不變。
  - 共同流程的測試改用假的供應商，不再透過 `LKAnthropicClient`；另加一個測試檢查套件的依賴方向。
  - 設定任一家的實際 API 測試金鑰時，測試 task 都每次執行。
  - 兩版同步的規則涵蓋三家供應商，對應表集中在 `kotlin/README.md`。
- 查證時發現 OpenAI 的文件新增了 HTTP 429 的代碼 `api_key_spend_limit_exceeded`（API 金鑰達到每月花費上限）。Kotlin 版一開始就把它分類成 `QuotaExceeded`。

沒有破壞性變更：`LKAnthropicClient` 與共用型別的公開 API 都不變。

**和 Swift 版的同步（決定不跟的項目）**：本 change 不改 `Sources/`，所以不觸發 Swift 版發版。以下四點 Kotlin 版和 Swift 版不同，寫進 `kotlin/README.md`「和 Swift 版刻意不同的地方」與 `docs/adding-a-provider.md` 第 7 章，由之後修改 Swift 版 OpenAI 或 Gemini 的 change 決定要不要跟：

- `api_key_spend_limit_exceeded`：Kotlin 版一律是額度用完。Swift 版在 HTTP 429 時，只有 `error.type` 是 `insufficient_quota` 才是額度用完，否則是可重試的限流；在串流的 `error` 事件與 `response.failed` 中，它是不認得的代碼，成為不可重試的 `invalidResponse`。
- OpenAI 的 `error` 事件：實際的 API 也會把錯誤放在巢狀的 `error` 物件裡，和文件寫的平的格式不同。Kotlin 版兩種都讀；Swift 版只讀平的格式，遇到巢狀格式時讀不到代碼，額度用完與政策阻擋都成為可重試的 `serviceUnavailable`（500）。
- 串流中的 `context_length_exceeded`（輸入超過 context window）：Kotlin 版是 `InvalidRequest`，和 HTTP 400 時相同；Swift 版是不認得的代碼，成為 `invalidResponse`。
- 新增的兩家 client 不讀用不到的欄位，這些欄位的型別不符不影響結果；Swift 版會先解碼其中一部分，型別不符時以格式錯誤失敗，或改用預設分類。例子：失敗的回應裡的用量、Gemini 的 `errors` 第二筆以後的內容、Google 通用錯誤格式的 `message` 與 `status`，以及 `details` 中不是物件或 `reason` 不是字串的項目（Kotlin 版略過那一項，繼續看下一項）。官方文件與實測中都沒有出現這種回應。

**發版**：這個 PR 改到 Kotlin 函式庫的檔案，合併後 `Kotlin Release` 會自動決定版號並發佈到 Maven Central，不能撤回。

## Capabilities

### New Capabilities

- `kotlin-openai-provider`: Kotlin 版的 `LKOpenAIClient`，包含建立方式、Responses API 的請求、回應保存設定、串流、結束與拒答、實際回應的模型、用量、錯誤與金鑰保護
- `kotlin-gemini-provider`: Kotlin 版的 `LKGeminiClient`，包含建立方式、Interactions API 的請求、回應保存設定、串流、結束狀態、實際回應的模型、用量、兩種錯誤格式與金鑰保護

### Modified Capabilities

- `kotlin-chat-client`: 新增「Kotlin HTTP exchange」與「Kotlin event stream decoding」（從 `kotlin-anthropic-provider` 移來，行為不變）；以 Anthropic 為前提的情境改成適用於任何 client
- `kotlin-anthropic-provider`: 移走上面兩項共用規則，改成引用；串流錯誤的範例補上「不認得的類型」與「沒有類型」兩列
- `kotlin-library`: 公開套件加上 `openai` 與 `gemini`，寫明套件的依賴方向；實際 API 測試的金鑰涵蓋三家供應商；寫明不是每個平台都有的行為由有它的平台的測試驗證（現況就是如此，例如 JVM 與 Android 的 `UnresolvedAddressException`）

## Impact

- Affected specs: 新增 `kotlin-openai-provider`、`kotlin-gemini-provider`；修改 `kotlin-chat-client`、`kotlin-anthropic-provider`、`kotlin-library`
- Affected code:
  - New:
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
    - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/ 的假供應商與共同流程測試，以及 openai、gemini 兩個測試套件
    - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - Modified:
    - kotlin/lkaikit/build.gradle.kts
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt（新增共用函式，既有行為不變）
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt（新增讀法，既有行為不變）
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt（只改說明）
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt（只改說明）
    - kotlin/lkaikit/src 的共同流程測試與三個平台的 LKAILiveTestSupport
    - kotlin/README.md
    - README.md
    - AGENTS.md
    - docs/adding-a-provider.md
    - docs/spectra/config.yaml
  - Removed: 無
- 依賴：不增加任何執行期或建置依賴
- 發佈：合併後自動發佈 Kotlin 版的下一個版本；Swift 版不發版
