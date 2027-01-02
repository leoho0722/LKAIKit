## Context

- Codex 由 `add-codex-provider` 加入，之後由 `fix-codex-review-findings`、`add-release-fallback-provider` 與 `fix-codex-error-details` 修改。owner 於 2027-01-02 決定全部移除。
- 對照 `add-codex-provider` 之前的程式（2027-01-02）：共用的四個 OpenAI 型別中，只有 `LKOpenAIStreamState` 的 `additionalInvalidRequestCodes` 與 `LKOpenAIErrorBody.Detail` 的 `message(labeledWith:)` 是為 Codex 加的，`LKOpenAIClient` 都不使用。`LKAIError.defaultInvalidRequest(httpStatusCode:message:)` 由 OpenAI 與 Gemini 使用，不是 Codex 專用。
- GitHub 上的 secret 與 variable（2027-01-02 查詢名稱）：AI 供應商的 secret 只有 `LKAI_ANTHROPIC_API_KEY` 與 `LKAI_CODEX_ACCESS_TOKEN`；兩個 fallback 的 variables 是 `codex` 與 `gpt-6.2-astra`。

## Goals / Non-Goals

**Goals:**

- repo 現行的程式、測試、workflow、規格與文件都不再支援或描述 Codex 供應商。
- `LKOpenAIClient`、Anthropic 與 Gemini 的行為不變。

**Non-Goals:**

- 不移除或改寫發版的 fallback 機制。
- 不指定新的 fallback 供應商。
- 不刪除 GitHub 的 secret 與 variable，由 owner 這一側在合併時處理。
- 不改封存的 change，也不改 Spectra skill 中的 `--agent codex`（那是開發工具，不是供應商）。

## Decisions

### 移除 Codex 供應商，不留相容的別名

**Supersedes**: add-codex-provider / Codex client 放在 LKAIOpenAI，以 package 存取層級宣告

`--provider codex` 直接由 swift-argument-parser 拒絕，和其他不認得的值相同。不另外寫「已移除」的訊息：那需要保留 `codex` 這個值與一則翻譯，而已知的使用者只有 owner 的 repo，它們可以固定在 `0.3.4`。

### 只為 Codex 存在的擴充點一併移除

**Supersedes**: add-codex-provider / lkai 在送出前拒絕已過期的 access token

移除 `LKAIChatProvider.validateCredential(_:now:)`、`missingCredentialError`、`LKOpenAIStreamState` 的 `additionalInvalidRequestCodes` 與 `message(labeledWith:)`。拿掉 Codex 之後，它們只剩一種結果，留著是沒有使用者的抽象。缺少金鑰時由 `LKAIChatInput` 直接丟出 `missingAPIKey(environmentName:)`，和加入 Codex 之前相同。之後有供應商的憑證會到期時再加回來，做法留在封存的 design。

`LKAIError.defaultInvalidRequest(httpStatusCode:message:)`、`LKOpenAIResponsesRequestBody.encodedData(for:shouldStoreResponses:)` 與 `LKAITestSupport` 的共用工具仍有使用者，保留。

### fallback 保留，範例改用 openai

**Supersedes**: add-release-fallback-provider / 發版在主要供應商失敗時改用 Codex 重送

fallback 的供應商與模型由 repository variables 決定，script 沒有寫死供應商，所以移除 Codex 之後仍能使用。測試與規格的範例改成 `openai` / `gpt-6-luna`：模型有實際 API 測試，workflow 也已經傳入 `LKAI_OPENAI_API_KEY`。文件寫明本 repo 目前沒有設定 fallback。

### 實際 API 測試改由 agent 執行

**Supersedes**: 02-add-openai-provider / 實際 API 測試以 gpt-6-luna 執行，由 owner 手動跑

模型不變，只改執行的人。只在既有規則要求時跑，只跑受影響的供應商，金鑰從 Keychain 讀進環境變數，不印出。

## Implementation Contract

- 行為：`lkai --provider codex …` 以退出碼 64 結束，stderr 第一行以 `Error: ` 開頭並含 `codex`；`lkai --help` 的供應商只有三個，也不提 `tokens.access_token`。
- 行為不變：三家供應商的請求、事件與錯誤對應；fallback 的啟用、重送與報告。
- 驗收：`swift test`、發版 script 測試、`actionlint` 與 `shellcheck` 通過；OpenAI 的實際 API 測試通過一次；`git grep -il codex` 扣掉封存的 change 與 Spectra skill 之後，只剩刻意保留的說明。
- 範圍外：GitHub 的設定、合併與發版。

## Risks / Trade-offs

- [合併後兩個 fallback 的 variables 仍是 `codex`] → 主要供應商成功時不受影響；失敗時，改用 fallback 的那一次以 64 結束，發版失敗，不會留下改到一半的版本。合併前把兩個 variables 一起刪除；只刪一個時，發版在送出請求前就失敗。
- [沒有 fallback] → Anthropic 額度不足時發版失敗，補足額度後重跑。要恢復 fallback 時，設定其他供應商的 secret 與兩個 variables。
- [其他 repo 使用 `--provider codex`] → setup action 不固定版本時會失敗；先固定在 `0.3.4`，或換供應商。
