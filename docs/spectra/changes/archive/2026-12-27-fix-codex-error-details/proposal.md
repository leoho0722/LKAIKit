## Problem

`lkai --provider codex` 遇到以下兩種錯誤時，使用者看不出真正原因：

1. ChatGPT 方案不含 Codex：服務回 HTTP 429、`error.type` 為 `usage_not_included`，或在串流中以同名的 `code` 回報。`lkai` 只印「已達到用量上限。」，使用者會等額度重置，實際上要換方案。
2. 工作區錯誤：服務回 403 `{"detail":{"code":"invalid_workspace_selected"}}`。`lkai` 只印「沒有使用這項服務的權限。」，看不到代碼，不知道要換工作區。

公開回報見 openai/codex issue 24495、29233（`invalid_workspace_selected`）與 19075（`deactivated_workspace`）。

## Root Cause

- `LKOpenAICodexClient` 把 `usage_not_included` 和 `usage_limit_reached` 都回報為 `.quotaExceeded`，這個 case 不帶文字，服務的代碼與說明都遺失。
- `LKOpenAICodexErrorBody` 只接受字串與清單的 `detail`，物件會解碼失敗。即使解得出來，`LKAIError.defaultInvalidRequest(httpStatusCode:message:)` 對 402、403 也回傳 nil，仍會落到不帶文字的預設分類。

## Proposed Solution

- `usage_not_included` 在 HTTP 與串流都改為回報 `.invalidRequest`，訊息是代碼加服務的說明。
- `detail` 是帶字串 `code` 的物件時，402、403 與預設分類歸為無效請求的狀態碼都回報 `.invalidRequest`，訊息是代碼。
- 402、403 把代碼放在 `error.code` 時也回報 `.invalidRequest`，訊息是代碼，有說明時加上說明。

代碼與說明因此留在錯誤裡，`lkai` 既有的 `Details:` 行會印出來。`.invalidRequest` 不可重試，也由共同流程遮蔽 access token。這會取代 `fix-codex-review-findings`「Codex 串流中的 usage_not_included 回報額度用完」，owner 已於 2026-12-27 同意。

## Success Criteria

- `swift test --filter LKOpenAICodexClientErrorTests`：兩種情況在 HTTP 與串流都得到帶代碼的 `.invalidRequest`，回顯的 access token 換成 `[REDACTED]`。
- 同一個 suite 中，`usage_limit_reached` 仍是額度用完，`{"detail":"Forbidden."}` 仍是沒有權限。
- `swift test` 全部通過。

## Impact

- Affected specs: codex-provider
- Affected code:
  - Modified:
    - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
    - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
    - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
    - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
    - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
    - docs/adding-a-provider.md
  - New: 無
  - Removed: 無
- Kotlin 版不必跟著改：Kotlin 版沒有 Codex，`LKOpenAIClient` 的行為不變。
- 發版：改到 `Sources/`，合併到 `main` 會自動發佈 Swift 版；不發佈 Kotlin 版。
