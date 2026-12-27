## Context

- `LKAnthropicClient` 兩版都只收 API 金鑰，放進 `x-api-key`。BuyLedger 3.0.0 起由後端以 Workload Identity Federation 換發短效 access token（`sk-ant-oat01-` 開頭，效期 1 小時），App 要用它呼叫 Messages API。
- 官方文件（2026-12-26 查證）：
  - access token 放在 `Authorization: Bearer <token>`；標頭表中 `x-api-key` 的說明是「A Developer API key. Legacy fallback for `Authorization`. Access tokens don't go in this header.」（`manage-claude/wif-reference`、`api/overview`）。
  - `Authorization: Bearer` 也接受 API 金鑰，兩種標頭只能送一個（`api/overview`、`manage-claude/api-keys`）。所以把 API 金鑰當成 access token 傳入時，服務不會拒絕。
  - 範例請求只帶 `authorization`、`anthropic-version` 與 `content-type`，沒有 `anthropic-beta`（`manage-claude/workload-identity-federation`）。所讀的頁面都沒有提到這種 token 需要 beta 標頭。
  - 憑證有問題時是 401 `authentication_error`，權限不足時是 403。文件只寫互動登入取得的 token 過期後會開始回 401，沒有寫 `error.type`，也沒有提到 workload identity federation 換到的 token。兩種標頭同時送出的結果同樣沒有寫。
- 同一個 repo 已有以 access token 建立的前例：`LKOpenAICodexClient.init(accessToken:urlSession:)`。
- 共同流程已經以建立 client 的憑證遮蔽錯誤文字（`fix-provider-error-details`「遮蔽金鑰放在共同流程，供應商只提供自己的憑證」），chat-client spec 寫的就是「the API key or access token that it was created with」。
- 第 7 章有兩列的觸發條件是「下一個修改 `LKAICore` 共同流程或 `LKAIAnthropic` 的 change」：Swift 版要不要不跟隨轉址、要不要在送出前檢查金鑰的字元。

## Goals / Non-Goals

**Goals:**

- 兩版都能以 access token 建立 `LKAnthropicClient`，送出正確的標頭。
- access token 的保密和 API 金鑰相同。
- 以 API 金鑰建立的寫法、行為與測試不變。

**Non-Goals:**

- 不換發、不更新、不保存 access token，也不檢查到期時間：取得與換新由 App 決定，client 只使用收到的值。
- `lkai` 不支援 Anthropic 的 access token：CI 使用 API 金鑰，沒有需求。
- OpenAI 與 Gemini 不加 access token：沒有需求。
- 不改 Swift 版以 API 金鑰建立時的轉址與字元行為，見「Swift 版的轉址與字元檢查只查證，不在這個 change 改」。
- 這個 change 不以真的 access token 呼叫 API：換發需要 BuyLedger 的後端。發佈前由 BuyLedger 以測試環境換到的 token 完成一次摘要。

## Decisions

### 以建立方式區分憑證種類，不看憑證的開頭文字

Swift 版新增 `init(accessToken:urlSession:refusalFallback:)` 與測試用的 `package init(accessToken:httpClient:refusalFallback:)`，和 `LKOpenAICodexClient` 的名稱一致。client 以私有的 enum 保存憑證與種類，`makeURLRequest(for:)` 依它選標頭，`credential` 交出同一個 `LKAIAPIKey` 給共同流程遮蔽。

- 否決：依 `sk-ant-oat01-` 開頭判斷。供應商改格式時會無聲送錯標頭，App 看到的只是金鑰無效。
- 否決：在現有的 init 加上種類的參數。參數名稱仍叫 `apiKey` 卻收 access token，容易放錯；兩個 init 讓呼叫端一定寫出種類。
- 否決：公開的憑證型別（例如 `LKAnthropicCredential`）。只有兩種、沒有共用的行為，多一個公開型別之後要跟著維護。
- 否決：新增 `LKAICore` 的共用憑證 enum。目前只有 Anthropic 需要，供應商的 change 不為自己的格式修改共用型別。

### Kotlin 版以 companion 的 withAccessToken 建立

`LKAnthropicClient(accessToken, engine)` 和現有的建構子參數型別相同（`String`、`HttpClientEngine`），不能並存，所以以 companion object 的 `withAccessToken(accessToken, engine)` 建立。現有的公開建構子保留原本的簽章，已經編譯好的取用端不受影響；內部另有一個 private 建構子收 `LKAnthropicMessagesApi`。

- 否決：頂層函式。companion 的函式在 `LKAnthropicClient.` 之後就找得到，也不佔用套件的名稱。
- 否決：以 `value class` 包裝 access token 讓建構子能多載。呼叫端多一個只用一次的型別。
- 內部以 `LKAnthropicCredentialKind`（internal enum）記錄憑證種類，由建立方式傳給 `LKAnthropicMessagesApi`。
- 共同流程的 `apiKey: LKAIApiKey` 不改名：它是 internal，改名要一起改三家與測試的假供應商；只在 KDoc 寫明它是建立 client 的憑證，access token 也放在這裡。

### access token 被拒絕時沿用 invalidAPIKey

401 `authentication_error` 仍是 `.invalidAPIKey`（Kotlin 是 `InvalidApiKey`），403 仍是 `.permissionDenied`。App 以這兩種區分「換新 token 可能成功」與「換新也不會成功」。

- 否決：新增「token 過期」的種類。文件沒有寫能分辨過期的代碼，client 分不出過期、撤銷與打錯。

### Swift 版的轉址與字元檢查只查證，不在這個 change 改

2026-12-26 以本機的 HTTP 伺服器實測 `URLSession`（macOS 27.3，`.ephemeral`）：

- 轉址：301、302、303、307、308 都會跟隨。`x-api-key` 會送到新的位置，換了埠號或主機也一樣；`Authorization` 一律不送，同一個主機也一樣。所以以 access token 建立的 client 轉址時不會外洩憑證，以 API 金鑰建立的會。
- 字元：值含有 LF 或 CRLF（結尾或中間）時，`URLRequest` 不保留這個標頭，請求不帶憑證送出；空白、tab、U+00A0、中文與 NUL 都會送出。三種情況都沒有丟出錯誤，憑證沒有進到錯誤的文字，也不能藉此插入其他標頭。

以 API 金鑰建立時不跟隨轉址，會改變四家共用的 HTTP 流程與既有行為，和這次的需求無關，所以另開 change；查證結果寫進 `docs/adding-a-provider.md` 第 7 章，觸發條件改成具體的情況。

## Implementation Contract

- **Swift 介面**：

  ```swift
  public init(accessToken: String, urlSession: URLSession, refusalFallback: LKAnthropicRefusalFallback = .disabled)
  package init(accessToken: String, httpClient: any LKAIHTTPClientProtocol, refusalFallback: LKAnthropicRefusalFallback = .disabled)
  ```

- **Kotlin 介面**：

  ```kotlin
  public class LKAnthropicClient : LKAIChatClient {
      public constructor(apiKey: String, engine: HttpClientEngine)
      public companion object {
          public fun withAccessToken(accessToken: String, engine: HttpClientEngine): LKAnthropicClient
      }
  }
  ```

- **行為**：兩版的標頭、內容、描述與錯誤依 `anthropic-provider` 的「Access token authorization」與 `kotlin-anthropic-provider` 的「Kotlin Anthropic access token authorization」。
- **原始憑證的讀取位置**：`unredactedValue` 仍只在 `makeURLRequest(for:)` 讀取；Kotlin 仍只經過 `LKAIApiKey.headerValue()`。
- **驗收**：
  - 新測試先失敗後通過；把種類的判斷改錯（兩種都送 `x-api-key`、兩種標頭都送、依開頭文字判斷）時測試失敗。
  - 以 API 金鑰建立的既有測試沒有修改而且通過。
  - `swift test`、iOS 模擬器建置、`./gradlew check :lkaikit:compileKotlinIosArm64` 通過，`spectra validate` 與 `spectra coverage` 沒有缺漏。
- **範圍內**：上述介面、兩版的測試、`README.md`、`kotlin/README.md`、`docs/adding-a-provider.md`、`AGENTS.md`。
- **範圍外**：版號、合併與發佈；`lkai`；OpenAI 與 Gemini；API 金鑰的轉址與字元行為。

## Risks / Trade-offs

- [還沒有以真的 access token 呼叫過] → 發佈前由 BuyLedger 以測試環境的 token 完成一次摘要；Kotlin 版發佈後不能撤回，所以在那之前不合併。
- [401 的錯誤名稱是 `invalidAPIKey`，用 access token 的 App 可能誤解] → 文件寫明 access token 過期或被撤銷時也是這個錯誤。
- [App 把 API 金鑰傳給 access token 的建立方式時，服務照樣接受，長效金鑰可能留在 App 裡] → 文件寫明 client 不會提醒；不在 client 檢查開頭文字，理由同「以建立方式區分憑證種類，不看憑證的開頭文字」。
- [轉址時 `Authorization` 被丟棄，App 會看到金鑰無效而不是轉址] → Messages API 的端點固定，文件沒有提到轉址；發生時憑證沒有外洩。
