## Problem

供應商回報錯誤時，App 有四種情況得到錯的種類，或看不到原因：

1. **Swift 版把 OpenAI 的永久錯誤當成可以重試。** OpenAI 的串流有時把錯誤放在巢狀的 `error` 物件裡：`{"type":"error","error":{"type":"insufficient_quota","code":"credit_balance_exhausted",…}}`。Swift 版的 `LKOpenAIClient` 與 `lkai` 的 codex 收到時，一律回報可以重試的 `.serviceUnavailable(statusCode: 500)`。額度用完時 App 會一直重試，政策阻擋也不是 `.refused`。Kotlin 版在 `0.1.1` 已經修正。
2. **Swift 版不認得兩個 OpenAI 代碼。** `api_key_spend_limit_exceeded`（API 金鑰達到每月花費上限）在 HTTP 429 時可能成為可以重試的 `.rateLimited`，在串流中是 `.invalidResponse`。串流中的 `context_length_exceeded`（輸入超過 context window）是 `.invalidResponse`，和 HTTP 400 時的 `.invalidRequest` 不同。
3. **Gemini 的部分 400 沒有原因，兩版相同。** 請求被 Google 的基礎服務擋下時（例如地區不支援），回應是 Google 通用格式，帶一句說明，但 App 收到的是沒有訊息的 `.invalidRequest`。
4. **服務在錯誤訊息中回顯金鑰時，錯誤的描述會含金鑰，兩版相同。** `.invalidRequest` 的訊息、`.refused` 的原因與 `.invalidResponse` 的說明都照原樣帶著服務的文字。三家的 spec 都寫明金鑰不出現在「any error it reports」，現在只有 401 做到。`lkai` 印出時會遮蔽，library 不會。

重現方式：以 `LKAIMockHTTPClient`（Swift）或 `MockEngine`（Kotlin）送出上述內容。第 1、2、4 項沒有對實際的 API 觸發過，依據列在 design 的 Context。

## Root Cause

- 第 1 項：`LKOpenAIStreamEvent` 依 API reference 把整個 `error` 事件解成 `LKOpenAIErrorBody.Detail`，沒有讀 `error` 物件。reference 只寫了平的格式。
- 第 2 項：`LKOpenAIErrorBody.Detail` 的代碼清單沒有這兩個代碼。
- 第 3 項：`LKGeminiGoogleErrorBody` 只用來判斷金鑰是否無效，其他情況交給預設分類，而預設分類沒有訊息可用。
- 第 4 項：共同流程 `makeStream(for:)` 原樣丟出供應商的錯誤，它不知道金鑰，各家也沒有自己遮蔽。

第 3、4 項要一起處理：保留更多服務的訊息，就多一條帶出金鑰的路徑。

## Proposed Solution

- `error` 事件有 `error` 物件時，依它的 `code` 與 `type` 分類；沒有時照原本的規則。`error` 物件與 `response.error` 的 `type` 是 `insufficient_quota` 時，也算額度用完，和 HTTP 的規則相同；沒有代碼、`type` 是 `invalid_request_error` 時是帶訊息的無效請求，不再是可重試的 500（兩版）。
- 兩個代碼加進 `LKOpenAIErrorBody.Detail`：`api_key_spend_limit_exceeded` 是額度用完，`context_length_exceeded` 是帶訊息的無效請求。Codex 沿用同一組規則，一起修正。
- 共同流程在交出錯誤之前，把服務文字中的金鑰換成 `[REDACTED]`。Swift 與 Kotlin 都做在共同流程，每家供應商只提供自己的金鑰，之後新增的供應商不會漏掉。
- 有了遮蔽之後，Gemini 的 Google 通用格式保留 `message`，兩版相同。
- Kotlin 版的 `response.error` 一起改成讀 `type`，讓兩版對同一份回應得到相同的種類。

這些做法修正的是分類與傳遞錯誤的地方，不是只在輸出時遮蓋。

## Success Criteria

- 新增的測試先失敗、修正後通過：Swift 的 `LKOpenAIClientErrorTests`、`LKOpenAICodexClientErrorTests`、`LKGeminiClientErrorTests`、`LKAIServerSentEventChatStreamingTests`，Kotlin 的 `LKOpenAIClientErrorTest`、`LKGeminiClientErrorTest`、`LKAICredentialRedactionTest`。
- `swift test`、`bash .github/scripts/release/tests/run-tests.sh`、`./gradlew check :lkaikit:compileKotlinIosArm64` 都通過。
- 以 Keychain 的金鑰與 Codex 的 access token 重跑實際 API 測試，兩版都通過，輸出不含金鑰。
- `grep -rn 'unredactedValue' Sources | grep -v '///'` 的結果符合 `docs/adding-a-provider.md` 第 3 章更新後的清單。
- `spectra coverage fix-provider-error-details` 沒有缺少的情境。

## Impact

- Affected specs: `chat-client`、`openai-provider`、`codex-provider`、`gemini-provider`、`kotlin-chat-client`、`kotlin-openai-provider`、`kotlin-gemini-provider`
- Affected code:
  - Modified:
    - Sources/LKAICore/Networking/LKAIAPIKey.swift
    - Sources/LKAICore/Chat/LKAIError.swift
    - Sources/LKAICore/Chat/LKAIServerSentEventChatStreaming.swift
    - Sources/LKAIAnthropic/LKAnthropicClient.swift
    - Sources/LKAIOpenAI/LKOpenAIClient.swift
    - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
    - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
    - Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift
    - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
    - Sources/LKAIGemini/LKGeminiClient.swift
    - Sources/LKAIGemini/LKGeminiGoogleErrorBody.swift
    - Sources/LKAIKitCLI/LKAIChatRunner.swift
    - Tests/LKAICoreTests/Chat/LKAIServerSentEventChatStreamingTests.swift
    - Tests/LKAICoreTests/Networking/LKAIAPIKeyTests.swift
    - Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift
    - Tests/LKAIOpenAITests/LKOpenAIClientErrorTests.swift
    - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
    - Tests/LKAIGeminiTests/LKGeminiClientErrorTests.swift
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIApiKey.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
    - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
    - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
    - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
    - README.md
    - kotlin/README.md
    - docs/adding-a-provider.md
    - AGENTS.md
  - New:
    - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAICredentialRedactionTest.kt
  - Removed: 無
- 發佈：合併後兩版都會自動發版（Swift 版改到 `Sources/`，Kotlin 版改到 `commonMain`）。公開 API 不變，App 不用改程式。Kotlin 版發佈到 Maven Central 之後不能撤回。
