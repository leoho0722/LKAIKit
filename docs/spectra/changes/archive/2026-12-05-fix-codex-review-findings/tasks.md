派工方式在 `/spectra-apply` 開始時決定；建置、測試、反向檢查、commit 與推送由主對話執行。

測試的做法：

- **新行為先寫測試**：`.spectra.yaml` 的 `tdd` 是 `true`。實作者同時交出測試與實作；主對話以反向檢查確認新測試在實作拿掉後會失敗（相當於先觀察到失敗），再確認加上實作後通過。
- **spec 標記**：為 `codex-provider` 或 `cli-chat` 情境寫或改的測試，上方加 `// spectra-scenario: <capability> / <情境>`，有範例時再加一行 ` / <範例>`，名稱照抄本 change 的 delta spec。
- **期望值的寫法**：沿用同一個測試檔既有的寫法（例如 `LKAIErrorTestSupport.Expectation`、`StreamErrorCase`、`ErrorResponseCase`、`CredentialCase`）。
- **測試資料**：access token 用 spec 範例表中的值，不用任何真實的 token。
- **排版與說明**：依 ios-dev-kit；每行不超過 100 字元，以字元數計，JSON 測試資料、token 字串與 `spectra-scenario` 標記行除外。

## 1. Codex 的錯誤處理（codex-provider）

- [x] 1.1 依 design「Codex 串流中的 usage_not_included 回報額度用完」，完成 codex-provider「Codex error mapping」的串流部分：`LKOpenAIStreamState` 新增 `init(additionalQuotaExhaustedCodes: Set<String> = [])`，`error` 事件與 `response.failed` 的 `code` 在集合中時丟出 `.quotaExceeded`；`LKOpenAICodexClient.makeEventMapper()` 傳入 `["usage_not_included"]`；兩個型別的說明跟著改。測試：`Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift` 的 `streamErrorCases` 依 codex-provider「Error in the middle of a stream」的 stream errors 範例表修改與新增三列（`error` 的 `usage_not_included` 改為額度用完、新增 `response.failed` 的 `usage_not_included` 為額度用完、新增 `error` 的 `usage_limit_reached` 為說明含代碼與訊息的無效回應），測試說明的 Note 跟著改。驗證：`swift test --filter LKOpenAICodexClientErrorTests` 通過；拿掉 `makeEventMapper()` 傳入的集合時，兩列 `usage_not_included` 失敗；`LKOpenAIClient` 的既有測試不改、全部通過。
- [x] 1.2 [after: 1.1] 依 design「Codex 的 detail 接受 FastAPI 驗證錯誤的清單」，完成 codex-provider「Codex error mapping」的 HTTP 部分：`LKOpenAICodexErrorBody` 改以自訂 `init(from:)` 解碼字串或清單形式的 `detail`，`detail: String` 保留為串接後的文字；`LKOpenAICodexClient.httpError(statusCode:headers:body:)` 的說明跟著改。測試：`errorResponseCases` 依 codex-provider「Classify HTTP error responses」的 error responses 範例表新增三列 422。驗證：`swift test --filter LKOpenAICodexClientErrorTests` 通過；把 `init(from:)` 改回只接受字串時，前兩列 422 失敗。

## 2. lkai 的 codex 憑證檢查（cli-chat）

- [x] 2.1 依 design「Codex access token 的到期檢查預留 5 分鐘」，完成 cli-chat「Codex access token expiry check」與「Input validation failures」第 11 條的新文字：`LKAIChatProvider.validateCredential(_:now:)` 的 codex 分支改成到期時間不晚於 `now` 加 300 秒就丟出 `.expiredCodexAccessToken(expiration:)`，300 秒寫成私有常數；`error.cli.expiredCodexAccessToken` 的 en 與 zh-Hant 改寫成「已經過了或距離現在不到 5 分鐘」，`%@` 的數量與順序不變；`LKAIChatInputError`、`LKAICLIText`、`LKAIChatInput` 中描述這條規則的說明跟著改。測試：`Tests/LKAIKitCLITests/LKAIChatProviderTests.swift` 的 `validateCredential` 範例依 cli-chat「Reject a token that expires within 5 minutes」的 expiry margin 範例表新增三列；既有各列的結果不變。驗證：`swift test --filter LKAIChatProviderTests` 通過；把緩衝改回 0 時，299 秒與 300 秒兩列失敗；`swift test --filter LKAICommandProcessTests` 的第十一列（`exp` 為 1 的 token）仍通過。
- [x] 2.2 [after: 2.1] 依 design「codex 缺少憑證時報 missingCodexAccessToken」，完成 cli-chat「Missing Codex access token message」：`LKAIChatInputError` 新增 `case missingCodexAccessToken` 與訊息 `error.cli.missingCodexAccessToken`（`LKAICLIText.errorMissingCodexAccessToken`，en 與 zh-Hant 都含 `access token`、`--apiKey`、`tokens.access_token`，環境變數名稱以 `%@` 代入），`LKAIChatProvider` 新增窮舉的 `missingCredentialError`，`LKAIChatInput.makeAPIKey(apiKey:provider:environment:)` 沒有憑證時丟出它。測試：`LKAIChatInputTests` 中 codex 缺少憑證的列改為 `.missingCodexAccessToken`；新增訊息測試，依 cli-chat「Translate the missing Codex access token message」的 missing token messages 範例表檢查兩種語言；`LKAICommandProcessTests` 新增一個測試，依「Report a missing Codex access token」檢查標準錯誤第一行、標準輸出與退出碼；`LKAICLITextTests` 若逐一列出 `%@` 的數量，補上新的 case。驗證：上述測試通過；把 `missingCredentialError` 的 codex 分支改回 `.missingAPIKey(environmentName:)` 時，新測試失敗；`grep -rn 'provider == .codex' Sources/LKAIKitCLI` 沒有結果。

## 3. 文件

- [x] 3.1 [after: 1.1, 1.2, 2.1, 2.2] `docs/adding-a-provider.md` 依本 change 的決定更新：第 3 章 Codex 的錯誤規則（串流的 `usage_not_included`、清單形式的 `detail`）、`LKOpenAIStreamState` 的新參數與反向義務、`LKAIChatProvider` 的 `missingCredentialError` 與到期緩衝（包括新增供應商時要改的清單），以及供應商對照表與第 7 章中描述舊行為的文字。驗證：主對話逐段對照 design 做內容審查；`grep -n '不另外處理任何代碼\|沒有可用的 API 金鑰' docs/adding-a-provider.md` 沒有描述舊行為的結果。

- [x] 3.2 [after: 2.1] `README.md` 與 `AGENTS.md` 描述 codex token 到期的句子補上 5 分鐘的緩衝（「已經到期或 5 分鐘內到期」）。驗證：主對話內容審查；`grep -n '到期' README.md AGENTS.md` 的每一處都與 cli-chat「Codex access token expiry check」一致。

## 4. 整體檢查

- [x] 4.1 [after: 3.1, 3.2] 清掉所有憑證變數執行完整 `swift test`（通過、0 個警告）、`bash .github/scripts/release/tests/run-tests.sh`（全部通過）、`spectra validate fix-codex-review-findings`、`spectra coverage fix-codex-review-findings`（沒有缺漏），以及 `grep -rn 'provider == .codex' Sources/LKAIKitCLI`（沒有結果）；把指令與結果記在本任務下方。

  執行結果（2026-12-05，以最後的工作目錄執行）：

  - `env -u LKAI_ANTHROPIC_API_KEY -u LKAI_OPENAI_API_KEY -u LKAI_GEMINI_API_KEY -u LKAI_CODEX_ACCESS_TOKEN swift test`：退出碼 0，0 個警告；7 個測試 target 依序 8、36、4、105、20、74、45 個測試通過（`LKAIKitCLITests` 由 103 個增為 105 個），實際 API 測試顯示為略過。
  - `bash .github/scripts/release/tests/run-tests.sh`：共 144 個測試，通過 144 個，失敗 0 個。
  - `spectra validate fix-codex-review-findings`：valid。
  - `spectra coverage fix-codex-review-findings --json`：annotated 14、excluded 0、missing 0。
  - `grep -rn 'provider == .codex' Sources/LKAIKitCLI`：沒有結果（退出碼 1）。
  - 反向檢查（每次只改一處、跑相關測試、再還原）：拿掉 `makeEventMapper()` 傳入的集合，兩列 `usage_not_included` 失敗；把清單形式的 `detail` 解碼改成空清單，兩列 422 失敗；緩衝改回 0，299 秒與 300 秒兩列失敗；codex 分支改回 `.missingAPIKey(environmentName:)`，新的程序測試與訊息測試失敗。還原後 `git status` 的 `Sources` 只剩本 change 的修改。
  - Codex 的實際 API 測試沒有重跑：這次只改錯誤分類與 `lkai` 的送出前檢查，需要 owner 每次同意才能連到服務。
