## 1. 錯誤分類

- [x] 1.1 完成 codex-provider「Codex error mapping」中方案不含 Codex 的部分，依 design「方案不含 Codex 回報帶代碼的無效請求」：HTTP 的 `error.type` 或串流的 `code` 為 `usage_not_included` 時，以訊息為 `usage_not_included: <服務的說明>`（沒有說明時只有代碼）的 `.invalidRequest` 失敗；`usage_limit_reached` 仍是額度用完，`LKOpenAIClient` 的行為不變。先改 `Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift` 的範例表並確認失敗，再實作。驗證：`swift test --filter LKAIOpenAITests` 通過。
- [x] 1.2 [after: 1.1] 完成 codex-provider「Codex error mapping」中物件 `detail` 的部分，依 design「物件形式的 detail 回報帶代碼的無效請求」：帶 `code` 的 402、403 與預設無效請求的狀態碼，以訊息為代碼的 `.invalidRequest` 失敗；沒有可用的 `code`，以及 401、429、5xx，走預設分類；兩種錯誤回顯的 access token 都換成 `[REDACTED]`。先加範例表的各列與遮蔽測試並確認失敗，再實作。驗證：`swift test --filter LKOpenAICodexClientErrorTests` 通過。

## 2. 文件與完整檢查

- [x] 2.1 [after: 1.2] `docs/adding-a-provider.md` 第 3、4 章與被取代的決策表描述新的分類、來源與查證日期。驗證：對照 design 逐段審查，`grep -n 'additionalQuotaExhaustedCodes' docs/adding-a-provider.md` 沒有把舊參數寫成現行做法的結果。
- [x] 2.2 [after: 2.1] 整個 package 的行為沒有退步，Codex 的型別仍沒有 `public` 宣告，`LKAICore` 沒有變更。驗證：`swift test` 全部通過；`grep -rn 'public' Sources/LKAIOpenAI/LKOpenAICodex*.swift | grep -v '///'` 沒有結果；`git diff --stat origin/main -- Sources/LKAICore` 沒有結果。

## 3. 審查意見

- [x] 3.1 [after: 2.2] codex-provider「Codex error mapping」的獨立審查意見都已處理：更正 `LKOpenAIStreamState` 型別說明的舊敘述；401 帶 `usage_not_included` 時不保留服務的文字；補上 5 列範例；design 與手冊寫明不處理 `error.code` 的格式。驗證：`swift test` 全部通過。
- [x] 3.2 [after: 3.1] 封存後的 PR 審查（依 `REVIEW.md`）有三項，都已處理：依 design「402 與 403 的 error.code 也回報帶代碼的無效請求」，補上 codex-provider「Codex error mapping」中 402、403 的 `error.code`；`LKOpenAICodexErrorBody.Detail` 的 case 補上 `- Parameter`；兩行超過 100 字元的內容斷行。封存的 spec 與正式的 spec 一起修改。驗證：新增的範例列先失敗再通過，`swift test` 全部通過。
