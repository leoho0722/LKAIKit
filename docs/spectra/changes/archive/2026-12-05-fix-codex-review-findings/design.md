## Context

`add-codex-provider` 已在 `feat/add-codex-provider` 封存並開了 PR #14。2026-12-05 對 PR 做 high 審查，找到四個問題，owner 決定合併前全部修正。四項分屬兩處：第 1、2 項在 `LKAIOpenAI` 的 Codex 錯誤處理，第 3、4 項在 `lkai` 的輸入檢查。

查證（2026-12-05，`openai/codex` 的 `main`）：

- `codex-rs/codex-api/src/error.rs` 的 `parse_terminal_provider_error` 處理串流終止錯誤，依 `code` 對應：`insufficient_quota`、`credit_balance_exhausted` 是 `QuotaExceeded`，`usage_not_included` 是 `UsageNotIncluded`。`codex-rs/codex-api/src/sse/responses_error_tests.rs` 以 `error` 事件與 `response.failed` 兩種形式測試這些代碼。
- `codex-rs/codex-api/src/api_bridge.rs` 的 HTTP 429 依 `error.type` 判斷 `usage_limit_reached`、`usage_not_included`，依 `error.code` 判斷 `insufficient_quota` 等；LKAIKit 的 HTTP 路徑已經一致，不改。
- `usage_limit_reached` 只出現在 HTTP 429，串流不處理它。

## Goals / Non-Goals

**Goals:**

- Codex 串流中的 `usage_not_included` 回報額度用完，和 HTTP 路徑一致。
- Codex 清單形式的 `detail` 保留成錯誤訊息。
- `lkai` 拒絕 5 分鐘內到期的 Codex access token。
- `lkai` 在 codex 沒有憑證時，訊息寫出要放的是 Codex 的 access token。

**Non-Goals:**

- 不改 `LKOpenAIClient` 的行為：新增的參數預設為空集合。
- 不改 HTTP 路徑的方案用量判斷（已和 Codex CLI 一致）。
- 串流不處理 `usage_limit_reached`：Codex CLI 只在 HTTP 429 判斷它。
- 不在 client 檢查到期時間，也不改 `LKAICore` 的 `LKAIError`；401 仍是沒有訊息的 `.invalidAPIKey`。
- 不放清單項目的 `input`、`type` 與 `ctx`：`input` 可能回顯請求內容。
- 其他供應商缺少金鑰的訊息不變。

## Decisions

### Codex 串流中的 usage_not_included 回報額度用完

**Supersedes**: add-codex-provider / 串流中的錯誤沿用 OpenAI 的規則

`LKOpenAIStreamState` 新增 `init(additionalQuotaExhaustedCodes: Set<String> = [])`。處理 `error` 事件與 `response.failed` 時，`code` 在這個集合中就丟出 `.quotaExceeded`，否則照原本的 `LKOpenAIErrorBody.Detail.streamError`。`LKOpenAICodexClient.makeEventMapper()` 傳入 `["usage_not_included"]`；`LKOpenAIClient` 不傳，行為不變。

- 推翻原決策的理由：原決策以「沒有觸發過」為由不加分支；Codex CLI 的原始碼與測試確認這個代碼會以串流終止錯誤出現。兩條路徑分類不同時，使用者在 CI 看到的錯誤種類取決於服務從哪條路徑回報，不一致。
- 參數和供應商無關，名稱不帶 Codex：符合 `docs/adding-a-provider.md` 第 3 章「沿用那一家的實作」的分歧界線（可以加和供應商無關的參數，不加以供應商命名的分支或旗標）。
- 集合的檢查放在政策性阻擋之前或之後沒有差別：兩組代碼不重疊。實作放在 `LKOpenAIStreamState` 的一個私有方法，`.failed` 與 `.error` 共用。
- 替代方案：把 `usage_not_included` 加進 `LKOpenAIErrorBody.Detail.isQuotaExhausted` 的共用清單：OpenAI 不回這個代碼，但 openai-provider spec 的代碼清單會多一個 Codex 的代碼，兩家的規則混在一起。不採用。

### Codex 的 detail 接受 FastAPI 驗證錯誤的清單

`LKOpenAICodexErrorBody` 改以自訂的 `init(from:)` 解碼：`detail` 是字串時照原樣；是物件清單、而且每一項都有字串 `msg` 時，每一項寫成 `loc` 以 `.` 串接、接 `: `、再接 `msg`（沒有 `loc` 或 `loc` 是空清單時只有 `msg`），各項以 `; ` 串接。`loc` 的元素可以是字串或整數。清單是空的、某一項沒有字串 `msg`，或 `detail` 是其他型別時，解碼失敗，`httpError` 回傳 nil，交給預設分類。屬性名稱維持 `detail: String`，`LKOpenAICodexClient.httpError` 不改。

- 清單形式是 FastAPI 的驗證錯誤格式；Codex 的 `{"detail":"…"}` 是 FastAPI `HTTPException` 的格式，所以同一個服務的 422 很可能是清單。這個形狀只依格式推論，沒有實際觸發過。
- 一項沒有 `msg` 就整個放棄、不跳過那一項：形狀和 FastAPI 不同時，不猜它的意思。

### Codex access token 的到期檢查預留 5 分鐘

`LKAIChatProvider.validateCredential(_:now:)` 的 codex 分支改成 `expiration` 不晚於 `now` 加 5 分鐘（300 秒）就丟出 `.expiredCodexAccessToken(expiration:)`；剛好等於 `now` 加 300 秒也拒絕。5 分鐘寫成 `LKAIChatProvider` 的私有常數。

- 5 分鐘涵蓋請求送達與 CI runner 的時鐘誤差；access token 的效期約 10 天，最後 5 分鐘被拒絕沒有實際損失。
- 訊息改成「在 <到期時間> 到期，已經過了或距離現在不到 5 分鐘」，case 名稱 `expiredCodexAccessToken` 不改，說明補上「或 5 分鐘內到期」。
- 替代方案：codex 收到 401 時在 `lkai` 補一行到期提示：要在 `LKAICommand` 依供應商比對錯誤，`add-codex-provider` 已刻意不在那裡寫 `provider == .codex`。不採用。

### codex 缺少憑證時報 missingCodexAccessToken

`LKAIChatInputError` 新增 `case missingCodexAccessToken`，排在 `missingAPIKey(environmentName:)` 之後、`expiredCodexAccessToken(expiration:)` 之前（case 依檢查的順序排列；兩者都是第 10 條規則）。`LKAIChatProvider` 新增 `var missingCredentialError: LKAIChatInputError`，以窮舉的 `switch self` 回傳：`anthropic`、`openai`、`google` 是 `.missingAPIKey(environmentName: apiKeyEnvironmentName)`，`codex` 是 `.missingCodexAccessToken`。`LKAIChatInput.makeAPIKey(apiKey:provider:environment:)` 沒有憑證時丟出 `provider.missingCredentialError`。

- 訊息的 String Catalog key 是 `error.cli.missingCodexAccessToken`，帶一個 `%@`（環境變數名稱，由 `LKAIChatProvider.codex.apiKeyEnvironmentName` 代入）；兩種語言都含 `access token` 與 `tokens.access_token`。
- 放在 `LKAIChatProvider` 的窮舉 `switch`：和 `validateCredential(_:now:)` 同一個理由，下一家憑證不是 API 金鑰的供應商加 case 時，編譯器會要求決定它的訊息。
- 替代方案：把共用訊息改成「沒有可用的憑證」：其他三家的使用者看到的訊息變得模糊，codex 的使用者仍不知道要放 `tokens.access_token`。不採用。

## Implementation Contract

**行為：**

- `LKOpenAICodexClient` 的串流收到 `code` 為 `usage_not_included` 的 `error` 事件，或 `response.error.code` 為 `usage_not_included` 的 `response.failed`，以 `.quotaExceeded` 失敗；已交出的文字片段保留。
- `LKOpenAIClient` 的串流收到同樣的事件，仍以 `LKAIError.unrecognizedStreamError(code:message:)` 的結果失敗。
- `LKOpenAICodexClient` 收到 `detail` 為清單的錯誤回應，狀態碼是預設分類歸為無效請求的狀態碼時，回報帶串接訊息的 `.invalidRequest`。
- `lkai --provider codex` 的 access token 到期時間不晚於目前時間加 5 分鐘時，退出碼 64，不送出請求。
- `lkai --provider codex` 沒有憑證時，退出碼 64，標準錯誤第一行含 `LKAI_CODEX_ACCESS_TOKEN` 與 `tokens.access_token`。

**介面：**

- `LKOpenAIStreamState.init(additionalQuotaExhaustedCodes: Set<String> = [])`（internal）。
- `LKOpenAICodexErrorBody` 的 `detail: String` 保留，解碼改為自訂 `init(from:)`；巢狀型別放在 `LKOpenAICodexErrorBody` 的 extension 中。
- `LKAIChatProvider.missingCredentialError: LKAIChatInputError`（internal）。
- `LKAIChatInputError.missingCodexAccessToken`；`LKAICLIText.errorMissingCodexAccessToken = "error.cli.missingCodexAccessToken"`。
- 到期訊息 `error.cli.expiredCodexAccessToken` 兩種語言改寫，`%@` 的數量與順序不變。

**失敗模式：**

- `detail` 的形狀不符合任何一種：落到預設分類，和修改前相同。
- token 讀不到到期時間：照常送出，和修改前相同。

**驗收：**

- 測試名稱與檔案見 tasks；清掉所有憑證變數的完整 `swift test` 通過、0 個警告。
- `grep -rn 'provider == .codex' Sources/LKAIKitCLI` 沒有結果。
- `spectra validate fix-codex-review-findings` 通過；`spectra coverage fix-codex-review-findings` 沒有缺漏。

**範圍：**

- 在範圍內：上述四項、對應的 spec 與測試，以及 `docs/adding-a-provider.md` 中相關的段落與表格。
- 不在範圍內：`LKAICore`、HTTP 路徑的方案用量判斷、其他供應商的訊息、發版流程。

## Risks / Trade-offs

- [清單形式的 `detail` 只依 FastAPI 的格式推論] → 形狀不同時落到預設分類，和修改前相同，不會更差。
- [5 分鐘的緩衝會拒絕還能用幾分鐘的 token] → token 效期約 10 天，影響只在最後 5 分鐘；訊息寫明原因與更新方式。
- [`LKOpenAIStreamState` 是和 Codex 共用的型別] → 新參數有預設值，`LKOpenAIClient` 的既有測試不改斷言、全部通過即確認 OpenAI 行為不變；依 `docs/adding-a-provider.md` 第 3 章的反向義務，同步更新手冊。
- [反向義務要求以 `LKOpenAICodexClientLiveTests` 重新確認] → 實際 API 測試每次都要 owner 同意、用到方案額度，本 change 沒有執行；`usage_not_included` 只依原始碼、無法以實際請求觸發，live 測試也驗證不到它。改動只在錯誤分類與輸入檢查，正常回答的串流路徑（`LKOpenAIStreamState` 的文字與結束事件）不變，由既有單元測試把關。
