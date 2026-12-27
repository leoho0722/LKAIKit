## Why

`LKAnthropicClient` 只能以 API 金鑰建立。BuyLedger 3.0.0 起不再把 Anthropic 的 API 金鑰放進 App，改由後端以 Workload Identity Federation 換發效期 1 小時的 access token；這種 token 要放在 `Authorization: Bearer`，官方文件寫明不能放進 `x-api-key`，所以現在的 client 用不了它。

## What Changes

- Swift 版的 `LKAnthropicClient` 新增 `init(accessToken:urlSession:refusalFallback:)`，送出 `Authorization: Bearer <access token>`，不送 `x-api-key`；其他標頭、請求內容、串流與錯誤分類都和以 API 金鑰建立時相同。
- Kotlin 版的 `LKAnthropicClient` 新增 `LKAnthropicClient.withAccessToken(accessToken, engine)`，行為和 Swift 版相同。
- access token 和 API 金鑰一樣不出現在 client 的描述與回報的錯誤裡，服務回顯時換成 `[REDACTED]`。
- 以 API 金鑰建立的寫法、行為與既有測試都不變，沒有破壞性變更。

## Capabilities

### New Capabilities

（無）

### Modified Capabilities

- `anthropic-provider`: 請求的憑證標頭依建立方式決定，新增 access token 的需求
- `kotlin-anthropic-provider`: 同上，Kotlin 版

## Impact

- Affected specs: `anthropic-provider`、`kotlin-anthropic-provider`
- Affected code:
  - Modified:
    - Sources/LKAIAnthropic/LKAnthropicClient.swift
    - Sources/LKAICore/Chat/LKAIError.swift（只改說明）
    - Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift
    - Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift
    - Tests/LKAIKitTests/ExportsTests.swift
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIException.kt（只改說明）
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClient.kt
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
    - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
    - README.md
    - kotlin/README.md
    - docs/adding-a-provider.md
    - AGENTS.md
  - New:
    - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicCredentialKind.kt
  - Removed: 無
- 發佈：合併後兩版都會自動發版（Swift 版改到 `Sources/`，Kotlin 版改到 `commonMain`）。Kotlin 版發佈到 Maven Central 之後不能撤回，所以合併前要先以真的 access token 確認，並由 owner 確認版號。
