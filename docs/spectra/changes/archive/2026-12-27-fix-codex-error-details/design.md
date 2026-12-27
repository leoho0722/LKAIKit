## Context

2026-12-27 查證 `openai/codex` 的 main（commit `b4e9f295c7b1c1c7c0ee9099799b9a0348b90458`）：

- `codex-rs/codex-api/src/api_bridge.rs`：HTTP 429 的 `error.type` 為 `usage_not_included` 時對應成 `UsageNotIncluded`，和 `UsageLimitReached` 分開；`codex-rs/protocol/src/error.rs` 給它的說明是要使用者升級方案。
- `codex-rs/codex-api/src/error.rs`：串流以 `code` 判斷 `usage_not_included`。
- `api_bridge.rs` 對 400、429、500 以外的狀態碼讀 `/detail/code`，沒有時讀 `/error/code`；403 的 `invalid_workspace_selected` 與 `codex_workspace_access_denied` 對應成 `WorkspaceAccessDenied`。
- openai/codex issue 24495、29233 貼出 `https://chatgpt.com/backend-api/codex/responses` 的 403 回應 `{"detail":{"code":"invalid_workspace_selected"}}`；issue 19075 貼出 `{"detail":{"code":"deactivated_workspace"}}`。
- openai/codex issue 9271 的留言（2026-03-11）貼出同一個端點的 403 回應 `{"error":{"message":null,"type":null,"code":"invalid_workspace_selected","param":null},"status":403}`；上游 `codex-rs/codex-api/src/api_bridge_tests.rs` 的 `only_an_explicit_workspace_403_stops_retries` 也測這個格式。

這些錯誤都沒有自己觸發過。

`LKAIError` 中，`.quotaExceeded` 與 `.permissionDenied` 不帶文字；`LKAICore` 的共用公開型別不可以為了單一供應商修改。

## Goals / Non-Goals

**Goals:**

- 方案不含 Codex 與工作區錯誤都不可重試，而且錯誤裡有服務的代碼。
- HTTP 與串流對 `usage_not_included` 的分類一致。
- `LKOpenAIClient` 的行為不變。

**Non-Goals:**

- 不修改 `LKAICore`，也不替 `.quotaExceeded`、`.permissionDenied` 加上文字。
- 不改變 `usage_limit_reached` 與字串 `detail` 的 402、403：前者確實是額度用完，後者維持預設分類。
- 不在串流中以 `type` 判斷 `usage_not_included`，維持 `fix-provider-error-details` 的範圍。
- 不讀 `detail` 物件中 `code` 以外的欄位，也不讀錯誤標頭中的代碼。

## Decisions

### 方案不含 Codex 回報帶代碼的無效請求

**Supersedes**: fix-codex-review-findings / Codex 串流中的 usage_not_included 回報額度用完

`usage_not_included` 改為 `.invalidRequest`，訊息是 `usage_not_included: <服務的說明>`；沒有說明，或說明只有空白時，只有代碼。401 除外，仍是金鑰無效，因為「Access token secrecy」規定 401 不保留服務的文字。HTTP 看 `error.type`，串流看 `code`，和 Codex CLI 相同。這也取代 `add-codex-provider`「HTTP 錯誤先判斷方案用量，再套 OpenAI 的規則，最後處理只有 detail 的格式」中 `usage_not_included` 的部分，那個決策的判斷順序與 `usage_limit_reached` 仍然有效。

`LKOpenAIStreamState` 的參數 `additionalQuotaExhaustedCodes` 只有 Codex 使用，改為 `additionalInvalidRequestCodes`，預設仍是空集合。「代碼加說明」的文字由 `LKOpenAIErrorBody.Detail` 的一個方法產生，HTTP 與串流共用，格式只寫在一處。

替代方案：

- 維持 `.quotaExceeded`：不帶文字，使用者看不到原因。不採用。
- `.invalidResponse`：能帶文字，但 `lkai` 會說「服務回傳了無法辨識的回應。」，而這是認得的代碼。不採用。
- 讓 `LKAICore` 的公開錯誤帶細節：分類最準，但會改公開 API，要另開 change。owner 選擇不採用。

### 物件形式的 detail 回報帶代碼的無效請求

`LKOpenAICodexErrorBody` 分成文字與代碼兩種 `detail`。`detail` 是物件，而且 `code` 是不只含空白的字串時為代碼；沒有這樣的 `code` 時視為解碼失敗，改用預設分類。只取 `code`，因為上游只讀它，其他欄位沒有查到格式，可能回顯請求內容。

代碼形式在 402、403 直接回報 `.invalidRequest`；其他狀態碼照舊交給 `LKAIError.defaultInvalidRequest(httpStatusCode:message:)`。所以 401 仍是金鑰無效，429 仍是限流，5xx 仍是服務不可用，可不可以重試都不變。

替代方案：

- 只認得列出的代碼：服務新增代碼時又會遺失，`deactivated_workspace` 也不在 Codex CLI 的清單。不採用。
- 修改 `defaultInvalidRequest` 讓 402、403 也帶訊息：會改變 OpenAI 與 Gemini。不採用。

### 402 與 403 的 error.code 也回報帶代碼的無效請求

同一個工作區錯誤，服務有時放在 `detail.code`，有時放在 `error.code`，兩種都要看得到代碼。402、403 沒有 `detail` 的代碼，而 `error.code` 不是空白時，回報 `.invalidRequest`，訊息是代碼，有 `error.message` 時加上說明。`detail` 的代碼優先，和 Codex CLI 相同；政策性阻擋、額度用完與方案用量在更前面判斷，所以不變；401 不套用，仍不保留文字。這條規則只寫在 `LKOpenAICodexClient`，`LKOpenAIClient` 的 402、403 不變。

這個決策在封存之後、合併之前依 PR 審查加入，取代原本「不處理 `error.code` 的格式」的範圍；當時寫的「沒有查到實例」不正確。

## Implementation Contract

- 行為：`lkai --provider codex` 遇到方案不含 Codex 時，標準錯誤是「無法處理這個請求。」與 `Details: usage_not_included: <服務的說明>`；遇到 403 `{"detail":{"code":"invalid_workspace_selected"}}` 時，第二行是 `Details: invalid_workspace_selected`。退出碼不變，仍是 1。
- 介面：沒有新的 `public` 或 `package` 宣告。`LKOpenAIStreamState.init(additionalInvalidRequestCodes: Set<String> = [])` 取代原本的參數。
- 失敗時的行為：`detail` 的形狀不符時走預設分類。訊息經過共同流程的憑證遮蔽。
- 驗收：codex-provider「Codex error mapping」的範例表與遮蔽 Scenario 都有測試，`swift test` 通過。
- 範圍內：`LKAIOpenAI` 的 Codex 錯誤分類、它的測試、spec 與 `docs/adding-a-provider.md`。範圍外：`LKAICore`、`LKAIKitCLI`、`kotlin/` 與發版流程。

## Risks / Trade-offs

- [403 的工作區錯誤不再是 `.permissionDenied`] → client 只給 `lkai` 使用，`lkai` 對兩者的退出碼相同；字串 `detail` 的 403 不變。
- [兩種錯誤只依原始碼與公開回報，沒有自己觸發過] → 形狀不符時落到原本的分類，不會比現在差。
- [`LKOpenAIStreamState` 與 `LKOpenAIErrorBody` 和 `LKOpenAIClient` 共用] → 新參數預設為空集合、新方法只由 Codex 的規則呼叫，既有的 OpenAI 測試把關；不執行實際 API 測試，因為這兩種錯誤無法用正常請求觸發。
