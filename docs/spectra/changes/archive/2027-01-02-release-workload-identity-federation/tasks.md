## 1. lkai

- [x] 1.1 `lkai --provider anthropic` 能以 access token 執行，依 design「lkai 以獨立的環境變數讀取 Anthropic 的 access token」，完成 cli-chat「API key resolution」「Input validation failures」的修改。先寫測試並確認失敗，再實作。驗證：`swift test --filter LKAIKitCLITests` 通過，包含請求標頭、兩個變數同時存在、都沒有值，以及兩種語言的訊息。

## 2. 發版

- [x] 2.1 發版 script 在 GitHub Actions 中換取 access token，依 design「換發由發版 script 做，不放進 lkai」「每次執行 lkai 之前各換一次」「換發失敗就停下，不改用 fallback」「只在 GitHub Actions 中換發」「token 只經過管線與環境變數」，完成 release-automation「Anthropic access token exchange」「API keys stay in the environment」「Release provider and model selection」「Release fallback provider」「Release script test isolation」的修改。先寫測試並確認失敗，再實作。驗證：`run-tests.sh` 全部通過，`shellcheck -x -s bash` 沒有意見。
- [x] 2.2 [after: 2.1] 兩個 workflow 只在需要的 job 有 `id-token: write`，不再引用 `LKAI_ANTHROPIC_API_KEY`，完成 release-automation「Release workflow trigger」、kotlin-release-automation「Kotlin release workflow」與 continuous-integration「Unit tests without real API keys」的修改。驗證：`run-tests.sh` 中檢查權限與 secret 的測試通過，`actionlint` 沒有意見。

## 3. 文件與完整檢查

- [x] 3.1 [after: 1.1, 2.2] 文件寫出設定步驟、失敗時的處理與憑證風險的變化，依 design「規則限定這個 repo 的 main」。驗證：逐一檢查 `git grep -n ANTHROPIC_API_KEY` 的結果，每一處都仍然正確；搜尋確認沒有組織、規則或 service account 的識別碼。
- [x] 3.2 [after: 1.1] 本機使用 API 金鑰的方式不變。驗證：以 Keychain 的金鑰執行 `lkai` 的實際 API 測試，輸出沒有金鑰。結果（2027-01-02）：OpenAI 與 Gemini 通過；Keychain 中的 Anthropic 金鑰已經失效（以 `curl` 直接呼叫 Models API 也是 401），沒有實測到成功的回答，Anthropic 的標頭由不連網的測試檢查，owner 換上新的金鑰後再補跑。
