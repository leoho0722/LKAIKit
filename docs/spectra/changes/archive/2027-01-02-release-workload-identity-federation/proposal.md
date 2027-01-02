## Why

2027-01-02 合併 PR #39 之後，Swift 版發版失敗：repository secret `LKAI_ANTHROPIC_API_KEY` 的金鑰已經失效（run 53310441815）。長效金鑰要人記得更換，外洩之後也要等到有人撤銷才失效。

owner 決定改用 Anthropic 建議的 CI 方式 Workload Identity Federation：GitHub Actions 每次執行時以自己的 OIDC token 換取短期的 access token，repo 不再保存 Anthropic 的金鑰。

## What Changes

- `lkai` 新增環境變數 `LKAI_ANTHROPIC_ACCESS_TOKEN`，`--provider anthropic` 時以 `Authorization: Bearer` 送出。它和 `LKAI_ANTHROPIC_API_KEY` 同時有值時，`lkai` 以退出碼 64 拒絕，不替使用者選；`--apiKey` 仍然優先於環境變數。
- 發版 script 在 GitHub Actions 中，每次以 `anthropic` 執行 `lkai` 之前換一個新的 access token，只傳給那一次的 `lkai`。缺少識別碼或換發失敗時停下，都在寫入 remote 之前。
- `release.yml` 的 `release` job 與 `kotlin-release.yml` 的 `prepare` job 加上 `id-token: write`，改傳 secret `ANTHROPIC_FEDERATION_RULE_ID` 與 `ANTHROPIC_ORGANIZATION_ID`，不再引用 `LKAI_ANTHROPIC_API_KEY`。
- 本機使用 API 金鑰的方式不變（`lkai`、發版的試跑、實際 API 測試）。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `cli-chat`: Anthropic 可以用 access token；兩種憑證同時存在時拒絕；說明列出新的環境變數
- `cli-output-language`: access token 被服務拒絕時，改用 `lkai` 自己的說明
- `release-automation`: 以 Workload Identity Federation 取得 Anthropic 的憑證、workflow 的權限與 secret、憑證不外洩的範圍、測試隔離
- `kotlin-release-automation`: `prepare` job 的權限與 Anthropic 的憑證
- `continuous-integration`: CI 也不定義 access token 的環境變數

## Impact

- Affected specs: cli-chat、release-automation、kotlin-release-automation、continuous-integration
- Affected code:
  - New:
    - Sources/LKAIKitCLI/LKAIChatCredential.swift
  - Modified:
    - Sources/LKAIKitCLI/LKAIChatInput.swift
    - Sources/LKAIKitCLI/LKAIChatInputError.swift
    - Sources/LKAIKitCLI/LKAIChatProvider.swift
    - Sources/LKAIKitCLI/LKAIChatRunner.swift
    - Sources/LKAIKitCLI/LKAICLIText.swift
    - Sources/LKAIKitCLI/LKAICommand.swift
    - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
    - .github/scripts/release/release-lib.sh
    - .github/workflows/release.yml
    - .github/workflows/kotlin-release.yml
    - .github/workflows/ci.yml
    - AGENTS.md
    - README.md
    - docs/SECURITY.md
    - docs/adding-a-provider.md
    - docs/releasing.md
    - kotlin/README.md
  - Removed: 無
- 新的外部端點：發版 script 連線到 `https://api.anthropic.com/v1/oauth/token` 與 GitHub 的 OIDC 端點。
- 由 owner 做：在 Claude Console 建立 issuer、service account 與 federation rule，並設定兩個 secret。**要在合併之前完成**：合併會觸發 Swift 版發版，缺少 secret 時在送出任何請求之前失敗。
- Kotlin 版不必跟著改程式：函式庫已有 `withAccessToken`，沒有 `lkai`。
- 發版：改到 `Sources/`，合併到 `main` 會自動發佈 Swift 版；沒有改到 Kotlin 函式庫的檔案，不發佈 Kotlin 版。
