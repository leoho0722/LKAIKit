## 1. 程式

- [x] 1.1 `lkai` 只認得三家供應商，依 design「移除 Codex 供應商，不留相容的別名」，完成 cli-chat「Chat request construction」「API key resolution」「Input validation failures」「Effort option」的修改，並移除「Codex access token expiry check」「Missing Codex access token message」。先改測試並確認 `allCases` 的測試失敗，再實作。驗證：`swift test --filter LKAIKitCLITests` 通過；執行 `lkai --provider codex -m x -p hi` 得到退出碼 64。
- [x] 1.2 [after: 1.1] `LKAIOpenAI` 沒有 Codex 的型別，也沒有只為它存在的參數，依 design「只為 Codex 存在的擴充點一併移除」，移除 codex-provider 的「Codex Responses request」「Access token claims」「Codex stream mapping」「Codex error mapping」「Access token secrecy」「Availability inside the package only」，並完成 chat-client「Credential redaction in errors」的修改。驗證：`swift test` 通過，`LKOpenAIClient` 既有的測試沒有修改預期值。

## 2. 發版

- [x] 2.1 workflow 不再傳入 `LKAI_CODEX_ACCESS_TOKEN`，fallback 依 design「fallback 保留，範例改用 openai」照常運作，完成 release-automation「Release provider and model selection」「Failed AI request」「Run report」「API keys stay in the environment」「Release script test isolation」「Release fallback provider」、kotlin-release-automation「Kotlin bump level and release notes prompts」與 continuous-integration「Unit tests without real API keys」的修改。驗證：`run-tests.sh` 全部通過，`actionlint` 與 `shellcheck -x -s bash` 沒有意見。

## 3. 文件與完整檢查

- [x] 3.1 [after: 1.2, 2.1] 文件不再把 Codex 寫成現行的供應商，只和它有關的已接受風險一併移除。驗證：逐一檢查 `git grep -in codex` 的結果，封存的 change 與 Spectra skill 以外，每一處都有保留的理由。
- [x] 3.2 [after: 3.1] 文件與測試的說明依 design「實際 API 測試改由 agent 執行」改寫，用獨立的 commit。驗證：搜尋「owner」與「手動」，沒有其他地方寫實際 API 測試由 owner 執行。
- [x] 3.3 [after: 1.2] `LKOpenAIClient` 對真實 API 的行為不變。驗證：以 Keychain 的金鑰執行一次 OpenAI 的實際 API 測試並通過，輸出沒有金鑰。
