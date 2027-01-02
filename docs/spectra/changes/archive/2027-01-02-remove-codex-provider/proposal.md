## Summary

移除 LKAIKit 的 Codex 供應商：`lkai --provider codex`、`LKOpenAICodex*` 型別、發版用的 access token，以及相關的規格與文件。發版的 fallback 機制保留。

## Motivation

Codex 只給 `lkai` 使用，實際用途是發版的 fallback。它的 access token 最多約 10 天就到期，要手動更新；端點沒有公開文件；在公開 repo 使用也不符合 Codex 的 CI 文件。owner 於 2027-01-02 被問到 token 要更新還是停用時，決定「跟 codex 有關的全數移除」。

## Proposed Solution

- `lkai` 只接受 `anthropic`、`openai`、`google`。`codex` 和其他不認得的值一樣，由解析器以退出碼 64 拒絕。
- 刪除 Codex 的 client、token 解析、錯誤格式，以及只為它存在的到期檢查與訊息。
- 和 OpenAI 共用的型別只拿掉為 Codex 存在的部分，`LKOpenAIClient` 的行為不變。
- 發版的 workflow 不再傳入 `LKAI_CODEX_ACCESS_TOKEN`。fallback 的規則不變，規格與測試的範例改用 `openai` / `gpt-6-luna`。
- 同時把實際 API 測試改為由 agent 執行（owner 於 2027-01-02 決定），用獨立的 commit。

## Impact

- Affected specs: codex-provider（整份移除）、chat-client、cli-chat、continuous-integration、release-automation、kotlin-release-automation
- Affected code:
  - Modified:
    - Sources/LKAICore/Chat/LKAIEffort.swift
    - Sources/LKAICore/Networking/LKAIAPIKey.swift
    - Sources/LKAIKitCLI/LKAICLIText.swift
    - Sources/LKAIKitCLI/LKAIChatInput.swift
    - Sources/LKAIKitCLI/LKAIChatInputError.swift
    - Sources/LKAIKitCLI/LKAIChatProvider.swift
    - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
    - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
    - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
    - Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift
    - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
    - .github/workflows/ci.yml
    - .github/workflows/release.yml
    - .github/workflows/kotlin-release.yml
    - .github/scripts/release/release-lib.sh
    - AGENTS.md
    - README.md
    - REVIEW.md
    - docs/SECURITY.md
    - docs/adding-a-provider.md
    - docs/releasing.md
    - kotlin/README.md
  - New: 無
  - Removed:
    - Sources/LKAIOpenAI/LKOpenAICodexAccessToken.swift
    - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
    - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
- 破壞性變更：移除 `lkai` 的 `--provider codex`。App 不受影響，Codex 的型別從來不是 `public`。
- Kotlin 版不必跟著改程式：它沒有 Codex。
- 發版：改到 `Sources/`，合併到 `main` 會自動發佈 Swift 版；只改到 `kotlin/README.md`，不發佈 Kotlin 版。
