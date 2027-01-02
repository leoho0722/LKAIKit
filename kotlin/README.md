# LKAIKit（Kotlin）

LKAIKit 的 Kotlin Multiplatform 版：和 Swift 版相同的一組和供應商無關的對話介面，加上 Anthropic、OpenAI 與 Google Gemini 的串流 client。程式全部寫在 common，Android、JVM 與 iOS 的行為相同。OpenAI 與 Gemini 從 `0.1.1` 開始提供，`0.1.0` 只有 Anthropic。`lkai` 只在 Swift 版。

Kotlin 版有自己的版號與發佈方式：版號寫在 `kotlin/gradle.properties` 的 `VERSION_NAME`，合併到 `main` 之後自動發佈到 Maven Central（見「發佈」），和 Swift 版的 `LKAIKitInfo.version` 無關。Kotlin 版的任何變更都不會觸發 Swift 版的發版。

## 需求

- Kotlin 2.5.0 以上。KMP 專案的 common 與 iOS 程式一定要 2.5.0 以上（klib 不保證向前相容）；只在 Android 或 JVM 模組使用時，舊版的 Kotlin 不保證能讀，也請用 2.5.0 以上。
- 提供的 target：

  | target | artifact | 說明 |
  | --- | --- | --- |
  | Android | `lkaikit-android`（AAR） | `minSdk` 31，以 `compileSdk` 37 建置 |
  | JVM | `lkaikit-jvm`（jar） | JVM 17 以上 |
  | `iosArm64` | `lkaikit-iosarm64`（klib） | iOS 實機 |
  | `iosSimulatorArm64` | `lkaikit-iossimulatorarm64`（klib） | Apple Silicon Mac 上的 iOS 模擬器 |

- iOS target 只給 KMP 專案的 Kotlin 程式使用，不輸出 Swift 能直接匯入的 framework。Swift App 請用 Swift 版。沒有 `iosX64`（Intel Mac 的模擬器）。

## 安裝

只要 `mavenCentral()`，不需要任何憑證。座標只寫根 artifact `io.github.leoho0722:lkaikit`，Gradle 依 target 選平台的 artifact。以下範例的版號換成 [`CHANGELOG.md`](CHANGELOG.md) 中最新的一版。

函式庫不依賴任何 Ktor engine，由 App 選擇並自己加入依賴：

| 平台 | engine 的 artifact | 建立方式 |
| --- | --- | --- |
| Android、JVM | `io.ktor:ktor-client-okhttp` | `OkHttp.create { config { readTimeout(60, TimeUnit.SECONDS) } }`（預設的讀取逾時只有 10 秒，見「engine 的設定」） |
| iOS | `io.ktor:ktor-client-darwin` | `Darwin.create()` |
| 測試 | `io.ktor:ktor-client-mock` | `MockEngine { ... }` |

KMP 模組：

```kotlin
kotlin {
    sourceSets {
        commonMain.dependencies {
            implementation("io.github.leoho0722:lkaikit:0.1.3")
        }
        androidMain.dependencies {
            implementation("io.ktor:ktor-client-okhttp:3.6.3")
        }
        iosMain.dependencies {
            implementation("io.ktor:ktor-client-darwin:3.6.3")
        }
    }
}
```

只有 Android 的模組：

```kotlin
dependencies {
    implementation("io.github.leoho0722:lkaikit:0.1.3")
    implementation("io.ktor:ktor-client-okhttp:3.6.3")
}
```

- 函式庫以 Ktor 3.6.3、kotlinx-coroutines 1.11.0、kotlinx-serialization-json 1.13.0 建置。App 用的版本較新時，Gradle 取較高的版本；Ktor 3 的 minor 版之間維持相容是 Ktor 的承諾，不是本 repo 的實測。
- engine 的 artifact 寫成和 `ktor-client-core` 相同的版本：函式庫把 `ktor-client-core` 帶到 3.6.3，Gradle 不會跟著升 App 寫的 engine，兩者版本不同時不保證能用。App 之後升 Ktor 時兩者一起升。
- R8 不需要額外的 keep 規則：函式庫不用 `kotlinx.serialization` 的編譯器 plugin。

### engine 的設定

函式庫不設定 engine，只在自己建立的 Ktor `HttpClient` 關閉轉址；逾時、log、重送都照 App 傳入的 engine，和 Swift 版由傳入的 `URLSession` 決定相同。

- **逾時**：函式庫不安裝 Ktor 的 `HttpTimeout`，逾時是 engine 自己的預設值。
  - OkHttp：連線、讀取、寫入各 10 秒。串流的回答中途超過 10 秒沒有資料時以 `Transport` 失敗（2026-12-22 以本機的伺服器實測：送出一個事件後停 12 秒，10.2 秒時失敗）。建議把讀取逾時設成和 iOS 相同的 60 秒：

    ```kotlin
    OkHttp.create { config { readTimeout(60, TimeUnit.SECONDS) } }
    ```

  - Darwin：Ktor 只在安裝 `HttpTimeout` 時改 `NSURLRequest` 的逾時，所以是 Apple 的預設：兩次收到資料之間超過 60 秒才逾時。
- **log 與重送**：engine 層的設定一樣作用在這個函式庫的請求。例如 OkHttp 的 `HttpLoggingInterceptor` 在 `HEADERS` 以上的等級會印出帶金鑰的標頭（Anthropic 的 `x-api-key` 或 `Authorization`、OpenAI 的 `Authorization`、Gemini 的 `x-goog-api-key`），`BODY` 還會印出對話內容；自己加的重送 interceptor 會讓同一個請求送出不只一次，每次都計費。
- **轉址**：不要在 OkHttp engine 的 `config {}` 打開轉址（`followRedirects(true)`）：函式庫在 Ktor 這一層關閉轉址，收到 3xx 時以 `LKAIException.InvalidResponse` 失敗；engine 自己跟隨轉址時，帶金鑰的標頭可能被送到新的位置。
- **驗證過的 engine**：連線失敗的分類依 OkHttp、Darwin 與 CIO 會丟出的例外（`kotlinx.io.IOException`，以及 CIO 查不到主機時的 `UnresolvedAddressException`）；以真的網路跑過的只有 OkHttp（JVM、Android host）與 Darwin（iOS 模擬器）。其他 engine 的連線錯誤不是這幾種時，會變成不可重試的 `InvalidResponse`。

## 使用方式

```kotlin
import io.github.leoho0722.lkaikit.LKAIChatClient
import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIEffort
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIMessage
import io.github.leoho0722.lkaikit.LKAIMessageRole
import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import io.ktor.client.engine.HttpClientEngine

// engine 由 App 建立、共用與關閉：
// - Android 傳入 OkHttp.create { config { readTimeout(60, TimeUnit.SECONDS) } }；預設只等 10 秒，模型思考較久時會失敗
// - iOS 傳入 Darwin.create()
suspend fun summarize(engine: HttpClientEngine, apiKey: String) {
    // 存成 LKAIChatClient 使用，App 只面對這個介面
    val client: LKAIChatClient = LKAnthropicClient(apiKey = apiKey, engine = engine)

    val request = LKAIChatRequest(
        model = "claude-opus-5-5",
        messages = listOf(LKAIMessage(role = LKAIMessageRole.USER, text = "用一句話介紹 Kotlin coroutines")),
        systemPrompt = "請以正體中文回答",
        maxOutputTokens = 1024,
        effort = LKAIEffort.HIGH,
    )

    // 等整段回答完成
    try {
        val response = client.invoke(request)
        println(response.text)
        println("${response.completion.finishReason} ${response.completion.usage}")
    } catch (e: LKAIException) {
        when (e) {
            is LKAIException.RateLimited -> println("請稍後再試：${e.retryAfter}")
            is LKAIException.Refused -> println("AI 拒絕回應")
            else -> println("失敗：${e.message}，可以重試：${e.isRetryable}")
        }
    }

    // 邊收邊顯示
    try {
        client.stream(request).collect { event ->
            when (event) {
                is LKAIChatStreamEvent.TextDelta -> print(event.text)
                is LKAIChatStreamEvent.Finished -> println("\n結束原因：${event.completion.finishReason}")
                else -> Unit
            }
        }
    } catch (e: LKAIException) {
        println("失敗：${e.message}")
    }
}
```

換供應商時只改建立 client 的那一行與模型名稱，其他程式不變：

| 供應商 | 建立 client | 金鑰的標頭 | 端點 |
| --- | --- | --- | --- |
| Anthropic | `LKAnthropicClient(apiKey, engine)` | `x-api-key` | `https://api.anthropic.com/v1/messages` |
| Anthropic（access token） | `LKAnthropicClient.withAccessToken(accessToken, engine)` | `Authorization` | 同上 |
| OpenAI | `LKOpenAIClient(apiKey, engine)` | `Authorization` | `https://api.openai.com/v1/responses` |
| Google Gemini | `LKGeminiClient(apiKey, engine)` | `x-goog-api-key` | `https://generativelanguage.googleapis.com/v1/interactions` |

- OpenAI 與 Gemini 的服務預設會保存回應，函式庫預設請它們不要保存（請求帶 `store: false`）。要保存時在建立 client 傳入 `shouldStoreResponses = true`。
- Anthropic 的 access token 是以 Workload Identity Federation 換到的短效 token。憑證的種類由建立方式決定，不從內容判斷，放錯時 client 不會提醒：access token 傳給建構子時服務不接受；API 金鑰傳給 `withAccessToken` 時，依官方文件服務仍會接受，長效金鑰可能因此留在 App 裡沒有人發現。client 不換新 token，也不檢查到期時間：過期前由 App 換新並重新建立 client。服務不接受 token（例如過期、被撤銷或打錯）時是 `LKAIException.InvalidApiKey`，換新後可能成功；`LKAIException.PermissionDenied` 是沒有權限，換新也不會成功。
- `stream` 回傳冷的 `Flow`：呼叫 `stream` 不送出請求，每次 `collect` 送出一次。依序交出 `TextDelta`，最後交出一次 `Finished` 後結束；失敗時以 `LKAIException` 結束，已經交出的文字不收回。
- 取消：
  - 取消收集的 coroutine（例如 `Job.cancel()`、`viewModelScope` 結束）時，HTTP 請求跟著中斷，`CancellationException` 原樣往外傳，不是 `LKAIException` 的一種。
  - 以 `first()`、`take()` 提早結束收集時，HTTP 請求一樣中斷，`first()`、`take()` 照常回傳，沒有例外。
  - 收集端自己丟出的例外原樣往外傳。
  - 收集的 coroutine 沒有取消，請求卻被 engine 自己中止（例如 App 在請求進行中呼叫 `engine.cancel()`）時，是 `Transport`，不是 `CancellationException`；和 Swift 版把 task 沒有取消時的 `URLError.cancelled` 當成 `transport` 相同。
  - `engine.close()` 不中斷進行中的請求，請求照常讀完或逾時。engine 關閉或取消之後再收集，一律以 `Transport`（`cause` 是 `CancellationException`）失敗，重試也不會成功，所以還會呼叫 `stream` 時不要關閉 engine。以上以 OkHttp engine 與 `MockEngine` 實測，Darwin engine 沒有實測。
- 不切換 dispatcher：請求與讀取都是 suspend，不會卡住呼叫端的執行緒。要換 dispatcher 時自己加 `flowOn`。
- 每次收集以傳入的 engine 建立一個 Ktor `HttpClient`，收集結束時關閉 client，不關閉 engine。engine 由 App 擁有：可以共用一個，不再使用時由 App 呼叫 `close()`。逾時、log 與轉址見「engine 的設定」。
- `LKAIException` 與 `LKAIChatStreamEvent` 之後可能新增子類別，`when` 要寫 `else`。`LKAIFinishReason` 與 `LKAIEffort` 之後也可能新增值（以 MINOR 升版），`when` 請寫 `else`；要儲存時存 `name`，不要存 `ordinal`。
- `effort` 有七個值：`NO_REASONING`、`MINIMAL`、`LOW`、`MEDIUM`、`HIGH`、`XHIGH`、`MAX`。沒給時不送 effort，由服務套用模型的預設值；思考與推理的 token 算在 `maxOutputTokens` 內。client 照原樣送出，服務不接受時收到 `LKAIException.InvalidRequest`，`developerMessage` 是服務的原文。支援的等級依供應商與模型而定，要在換供應商時保留等級，選 `LOW`、`MEDIUM`、`HIGH`：依 2026-12-05 的查證，三家都列為可用、也沒有實測被拒絕的只有這三個，其中三家都實測接受的只有 `LOW`。
- 請求在收集時、送出前檢查：模型是空字串、沒有任何訊息，或 `maxOutputTokens` 小於 1 時，丟出 `LKAIException.InvalidRequest`，不送出請求。
- 金鑰（包含 access token）只放在上表的標頭，不出現在網址、`toString()` 與錯誤訊息；client 只把金鑰保存在記憶體。金鑰含有可見 ASCII（U+0021 到 U+007E）以外的字元時（例如結尾多了 LF 或空白），收集時丟出沒有 `cause` 的 `InvalidApiKey`，不送出請求：Ktor 與 OkHttp 檢查標頭值時丟出的例外訊息含有整個值，不先擋下的話金鑰會進到錯誤的 `cause`。`LKAIChatRequest`、`LKAIMessage`、`TextDelta` 與 `LKAIChatResponse` 的 `toString()` 只列出文字長度，不含對話內容。
- 錯誤的 `message` 是每個種類固定的英文，不含金鑰、網址、服務的技術文字或拒答原因，可以寫進 log。只記錄 `message` 或 `toString()`，不要把整個例外交給 log（例如 `Log.e(tag, "...", e)`）：stack trace 會連 `cause` 的文字一起印出。細節放在各種類的欄位：
  - 服務的文字放在 `InvalidRequest` 的 `developerMessage`、`Refused` 的 `detail` 與 `InvalidResponse` 的 `reason`。其中出現的金鑰已經換成 `[REDACTED]`；服務自己打碼或編碼過的片段認不出來，請求內容也可能被引用，記錄 log 前先確認可以留下這些文字。
  - `Transport` 的 `cause` 是 engine 原本的例外，它的文字可能含端點網址（上表的固定網址，不含金鑰與查詢參數），記錄 log 時不要直接印出 `cause` 的文字。
  - `Refused` 的 `detail` 可能是模型寫的說明或拒答文字，會引用使用者的內容，記錄 log 時比照使用者的內容處理。
- 以 `-ea`（開啟 assertion）執行，或開啟 kotlinx.coroutines debug 模式的 JVM App：kotlinx.coroutines 會在例外跨過 coroutine 時換成複本（`cause` 是原本的例外），所以接到的 `LKAIException` 可能不是函式庫丟出的同一個物件。請依型別與欄位判斷，不要比較物件是否相同。Android、iOS 與一般執行的 JVM App 不受影響。
- 寫測試替身時，實作 `stream` 即可（例如回傳 `flowOf(...)`），`invoke` 用預設實作；`LKAIException` 各種類與兩種事件的建構子是公開的，測試可以自己建立。

## 公開 API

套件 `io.github.leoho0722.lkaikit`：

| 型別 | 內容 |
| --- | --- |
| `LKAIChatClient` | interface：`stream(request): Flow<LKAIChatStreamEvent>`；`suspend invoke(request): LKAIChatResponse`（預設實作，串接 `stream` 的文字） |
| `LKAIChatRequest` | `model`、`messages`、`systemPrompt`（預設 `null`）、`maxOutputTokens`、`effort`（預設 `null`） |
| `LKAIMessage`、`LKAIMessageRole` | 一則訊息的角色（`USER`、`ASSISTANT`）與文字；系統指示放在 `LKAIChatRequest.systemPrompt` |
| `LKAIEffort` | 思考與推理的等級，七個值見上一節 |
| `LKAIChatStreamEvent` | `TextDelta(text)`、`Finished(completion)` |
| `LKAIChatResponse` | `invoke` 的結果：`text`、`completion` |
| `LKAIChatCompletion` | `finishReason`、`usage`（沒有回報時 `null`）、`respondingModel`（實際回答的模型，沒有回報時 `null`） |
| `LKAIFinishReason` | `COMPLETED`、`MAX_OUTPUT_TOKENS`（用完 `maxOutputTokens`；OpenAI 與 Gemini 在生成中塞滿 context window 時也是這個）、`CONTEXT_WINDOW_EXCEEDED`（生成中塞滿 context window，只有 Anthropic 會回報） |
| `LKAIUsage` | `inputTokens`、`outputTokens`、`cachedInputTokens`、`reasoningOutputTokens`（後兩項沒有回報時 `null`） |
| `LKAIException` | 所有失敗的共同父類別，種類見下表 |

套件 `io.github.leoho0722.lkaikit.anthropic`：

| 型別 | 內容 |
| --- | --- |
| `LKAnthropicClient(apiKey: String, engine: HttpClientEngine)` | Anthropic Messages API 的串流 client：端點 `https://api.anthropic.com/v1/messages`、`anthropic-version: 2026-10-21`，與 Swift 版相同 |
| `LKAnthropicClient.withAccessToken(accessToken: String, engine: HttpClientEngine): LKAnthropicClient` | 以 access token 建立同一個 client，憑證放在 `Authorization: Bearer`；對應 Swift 版的 `init(accessToken:urlSession:refusalFallback:)` |

套件 `io.github.leoho0722.lkaikit.openai`：

| 型別 | 內容 |
| --- | --- |
| `LKOpenAIClient(apiKey: String, engine: HttpClientEngine, shouldStoreResponses: Boolean = false)` | OpenAI Responses API 的串流 client：端點 `https://api.openai.com/v1/responses`，與 Swift 版相同 |

套件 `io.github.leoho0722.lkaikit.gemini`：

| 型別 | 內容 |
| --- | --- |
| `LKGeminiClient(apiKey: String, engine: HttpClientEngine, shouldStoreResponses: Boolean = false)` | Gemini Interactions API `v1` 的串流 client：端點 `https://generativelanguage.googleapis.com/v1/interactions`，與 Swift 版相同 |

`LKAIException` 的種類（`isRetryable` 表示原封不動再送一次是否可能成功）：

| 種類 | 欄位 | `isRetryable` | Swift 版 `LKAIError` |
| --- | --- | --- | --- |
| `InvalidApiKey` | 無 | false | `invalidAPIKey` |
| `PermissionDenied` | 無 | false | `permissionDenied` |
| `RateLimited` | `retryAfter: Duration?` | true | `rateLimited(retryAfter:)` |
| `QuotaExceeded` | 無 | false | `quotaExceeded` |
| `ServiceUnavailable` | `statusCode: Int`、`retryAfter: Duration?` | true | `serviceUnavailable(statusCode:retryAfter:)` |
| `InvalidRequest` | `developerMessage: String?` | false | `invalidRequest(message:)` |
| `Refused` | `detail: String?` | false | `refused(detail:)` |
| `Transport` | `cause: Throwable` | true | `transport(underlying:)` |
| `InvalidResponse` | `reason: String` | false | `invalidResponse(reason:)` |
| 沒有（`CancellationException`） | — | — | `cancelled` |

`retryAfter` 是 `kotlin.time.Duration`，`null` 只代表不知道要等多久，不代表可以立刻重試。

## 和 Swift 版刻意不同的地方

- **冷的 `Flow`**：Swift 版呼叫 `stream(_:)` 時就送出請求；Kotlin 版每次收集才送出。
- **取消**：照 Kotlin 慣例傳遞 `CancellationException`，沒有對應 Swift `cancelled` 的種類。
- **沒有在地化的說明**：Swift 版的 `LKAIError` 說明有英文與正體中文；Kotlin 版的 `message` 只有固定的英文，要顯示給使用者的文字由 App 依種類決定。
- **不跟隨轉址**：Swift 版的 `URLSession` 預設會跟隨轉址，`x-api-key` 會送到新的位置，`Authorization` 不會（2026-12-26 在 macOS 27.3 實測，iOS 沒有測）；Kotlin 版收到 3xx 時以 `InvalidResponse` 失敗。
- **先檢查金鑰的字元**：Kotlin 版在送出前拒絕含有可見 ASCII 以外字元的金鑰（`InvalidApiKey`）；Swift 版照原樣交給 `URLSession`，含有 LF 或 CRLF 時 `URLSession` 不送出那個標頭，其他字元照樣送出（2026-12-26 在 macOS 27.3 實測，iOS 沒有測）。
- **逾時的預設值**：兩版都不自己設定逾時。Swift 版與 Kotlin 的 Darwin engine 是 Apple 的 60 秒；Android 與 JVM 用的 OkHttp engine 預設是 10 秒，要由 App 調整（見「engine 的設定」）。
- **結束原因是 enum**：Swift 版的 `LKAIFinishReason` 標 `@nonexhaustive`，新增 case 不破壞 App；Kotlin 版是一般 `enum class`，新增值會讓沒寫 `else` 的 `when` 編譯失敗，所以新增值時升 MINOR。不改成抽象類別的理由見 `add-android-library` 的 design。
- **沒有拒答備援**：Swift 版 `LKAnthropicClient` 的 `refusalFallback` 沒有移植，拒答一律以 `Refused` 丟出。
- **用不到的欄位**：Kotlin 版的 OpenAI 與 Gemini 只讀決定結果需要的欄位，其他欄位的型別不符時不影響結果。Swift 版會先解碼其中一部分（例如失敗的回應裡的用量），型別不符時以格式錯誤失敗，或改用預設分類。有兩個欄位兩版都用得到，但型別不符時的結果不同：`response.failed` 的錯誤裡的 `type` 與 Google 通用格式的 `message` 不是字串時，Kotlin 版當成沒有這個欄位；Swift 版前者是格式錯誤，後者改用預設分類。官方文件與實測中都沒有出現這種回應。
- **以 access token 建立**：Swift 版是另一個 init；Kotlin 版的兩個建構子參數型別相同、不能並存，所以是 companion object 的 `withAccessToken`。
- **命名**：照 Kotlin 慣例，`LKAIChatClientProtocol` 叫 `LKAIChatClient`、`LKAIError` 叫 `LKAIException`，縮寫只大寫第一個字母（`InvalidApiKey`），enum 的值用大寫底線（`MAX_OUTPUT_TOKENS`）；`invalidRequest` 的 `message` 叫 `developerMessage`，因為 `Throwable.message` 已經有其他用途。

## 開發

需要 macOS（iOS 的 target 只能在 macOS 編譯與測試）、JDK 17 以上、Android SDK（platform 37 與 Build Tools，缺少的由 AGP 自動下載）與 Xcode 27。Android SDK 的位置由環境變數 `ANDROID_HOME`，或 git 忽略的 `kotlin/local.properties` 的 `sdk.dir` 指定。以下指令都在 `kotlin/` 執行：

```bash
./gradlew check                              # JVM、Android host 與 iOS 模擬器的測試
./gradlew :lkaikit:jvmTest --tests 'io.github.leoho0722.lkaikit.anthropic.LKAnthropicClientStreamTest'   # 只跑 JVM 的一個類別
./gradlew :lkaikit:publishToMavenLocal       # 發佈到本機的 ~/.m2，不需要憑證，也不簽章
```

實際呼叫 API 的測試會產生費用，每家只在測試程序讀得到自己的金鑰時呼叫；沒有時 JVM 與 Android host 顯示為略過，iOS 直接結束、不呼叫 API：

| 測試 | 環境變數 |
| --- | --- |
| `LKAnthropicClientLiveTest` | `LKAI_ANTHROPIC_API_KEY` |
| `LKOpenAIClientLiveTest` | `LKAI_OPENAI_API_KEY` |
| `LKGeminiClientLiveTest` | `LKAI_GEMINI_API_KEY` |

iOS 模擬器的測試程序只收到 `SIMCTL_CHILD_` 開頭的環境變數（去掉前綴後的名稱），所以三個 target 都要跑時，每一家的兩個變數都要設。以 Anthropic 為例：

```bash
xcrun simctl boot <模擬器的 UDID>   # UDID 見 xcrun simctl list devices available
LKAI_ANTHROPIC_API_KEY=<金鑰> SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY=<金鑰> \
  ./gradlew -Plkaikit.iosSimulatorDevice=booted check
xcrun simctl shutdown <模擬器的 UDID>
```

- iOS 的實際 API 測試要在開機的模擬器執行，並以 Gradle property `lkaikit.iosSimulatorDevice` 指定那台模擬器（UDID，或 `booted`）：KGP 預設以 `simctl spawn --standalone` 在沒有開機的模擬器執行測試，這種程序無法驗證任何 TLS 憑證，Darwin engine 會回報 `NSURLErrorDomain` 的 -1202 或 -1200，測試以 `Transport` 失敗。沒有指定時照 KGP 的預設，`./gradlew check` 與 CI 不需要先開機。
- 不需要 `--rerun`：金鑰不是測試 task 的輸入，所以環境裡有任何 `LKAI_` 或 `SIMCTL_CHILD_LKAI_` 開頭、`_API_KEY` 結尾而且有值的變數時，`lkaikit/build.gradle.kts` 讓所有測試 task 不追蹤狀態，每次都執行、結果也不存進 build cache。沒有金鑰時照常可能是 `UP-TO-DATE` 或 `FROM-CACHE`。
- 不開啟 Gradle 的 configuration cache（`gradle.properties`）：Kotlin/Native 的測試 task 在設定階段讀取全部的環境變數，開啟後金鑰可能被寫進 `.gradle` 的快取檔案。
- CI：每個 PR 由 `.github/workflows/kotlin.yml` 在 `xcode-27` runner 以 JDK 17 執行 `./gradlew check :lkaikit:compileKotlinIosArm64`（`iosArm64` 只能在實機執行，沒有測試，`check` 也不編譯它），不提供任何金鑰。

### 開發規範

- 程式寫在 `commonMain`。平台的 source set 只放 common 做不到的部分（目前只有「哪些例外算連線失敗」的 `actual`）；main 的 source set 不用 `android.*` 與 `java.net.http`。
- 命名：與供應商無關的型別是 `LKAI<名稱>`，供應商的型別是 `LK<供應商><名稱>`（例如 `LKAnthropicClient`），放在 `io.github.leoho0722.lkaikit.<供應商>` 套件。以 explicit API 模式編譯，公開宣告一律寫明可見度；只給函式庫自己用的宣告是 `internal`。
- 之後可能新增種類的型別（`LKAIException`、`LKAIChatStreamEvent`）是建構子為 `internal` 的抽象類別，不用 `sealed`：`sealed` 讓 App 的 `when` 不寫 `else` 也能編譯，之後新增種類就會破壞 App。公開的值型別用一般 `class`、自己實作 `equals`、`hashCode`、`toString`，不用 `data class`；新增欄位時加在建構子最後並給預設值，並在 `LKAIValueTypesTest` 的等值測試加一個只差那個欄位的值。預設值只保住原始碼相容：已經編譯好的取用端會找不到舊的建構子，處理的時機見「延後處理的事項」。
- 固定的值集合（`LKAIFinishReason`、`LKAIEffort`）用 `enum class`。新增值時升 MINOR，並在 `kotlin/CHANGELOG.md` 標明；不改成抽象類別。
- `LKAIChatClient` 新增成員時一定要有預設實作：App 會實作它當測試替身，沒有預設實作的新成員會破壞 App 的替身。
- 套件的依賴方向：`io.github.leoho0722.lkaikit` 不匯入任何供應商的套件，供應商的套件之間也不互相匯入，和 Swift 版的 target 相同。它們在同一個 Gradle 模組，編譯器不會擋，由 `LKAIPackageDependencyJvmTest` 檢查；新增供應商時把套件名稱加進它的 `KNOWN_PROVIDERS`。
- 測試放在 `commonTest`，以 Ktor 的 `MockEngine` 執行，不連網；測試函式以中文命名「受測對象_情境_預期結果」（例如 `stream_要求只回一個詞_以完成結束且文字不為空`），上方依 spec 加 `// spectra-scenario: <capability> / <情境>`。共同流程的測試用假的供應商 `LKAIFakeChatClient`，各家的測試只測自己的格式。
- 行為以 spec 為準：`docs/spectra/specs/` 的 `kotlin-library`，以及下面「和 Swift 版同步」對照表中的四份。所有 client 都相同的規則寫在 `kotlin-chat-client`，各家的 spec 只寫自己的格式並引用它。
- 發佈的檢查：`lkaikit/build.gradle.kts` 以 Gradle 的型別 `PublishToMavenRepository` 認上傳的 task，讓它們依賴 `checkReleaseState` 與 `check`。升級 `com.vanniktech.maven.publish`、KGP 或 Gradle 之後，對 `publishToMavenCentral` 與 `publishAndReleaseToMavenCentral` 各執行一次 `--dry-run`，確認 `checkReleaseState` 排在每個測試 task 與所有上傳之前，`publishToMavenLocal` 不含它；plugin 改成不用這個型別上傳時，改寫 build script 的那一段。
- **升級建置時執行的第三方程式要特別審查**：`gradle/libs.versions.toml` 裡的 Gradle plugin（`com.vanniktech.maven.publish`、KGP、AGP）與 Gradle wrapper。發佈時它們在有簽章金鑰、Central token 與可以寫入 repo 的 `GITHUB_TOKEN` 的 job 中執行，而合併之後不再有人確認。合併之前看過新版本的來源與變更說明；Gradle wrapper 另外由 `setup-gradle` 驗證 checksum。
- **和 Swift 版同步**：Kotlin 版是 Swift 版的移植，兩版各以自己的 spec 為準，一邊改了另一邊不會自動跟著改。對照表（`AGENTS.md`、`docs/adding-a-provider.md` 與 `docs/spectra/config.yaml` 都指向這裡，Kotlin 版新增供應商時在這裡加一列）：

  | 範圍 | Swift 的程式 | Swift 的 spec | Kotlin 的套件 | Kotlin 的 spec |
  | --- | --- | --- | --- | --- |
  | 共同流程與共用型別 | `Sources/LKAICore` | `chat-client` | `io.github.leoho0722.lkaikit` | `kotlin-chat-client` |
  | Anthropic | `Sources/LKAIAnthropic` | `anthropic-provider` | `io.github.leoho0722.lkaikit.anthropic` | `kotlin-anthropic-provider` |
  | OpenAI | `Sources/LKAIOpenAI` | `openai-provider` | `io.github.leoho0722.lkaikit.openai` | `kotlin-openai-provider` |
  | Gemini | `Sources/LKAIGemini` | `gemini-provider` | `io.github.leoho0722.lkaikit.gemini` | `kotlin-gemini-provider` |

  - 移植基準：四個範圍都移植自 Swift 版 `0.3.1`（tag `0.3.1`，commit `0ac2374`），再加上兩版同時做的修改：`fix-provider-error-details`（OpenAI 的錯誤、Gemini 的錯誤說明、遮蔽錯誤文字中的金鑰）與 `add-anthropic-access-token`（以 access token 建立 `LKAnthropicClient`）。移植 Swift 版變更的 PR，依「發佈」的「合併之前」對帳後更新這一行，寫明對應到 Swift 版的哪一版。
  - Swift 版改了表中任何一列的行為（spec 或程式，不改 spec 的修正也算）時，檢查同一列的 Kotlin 版要不要跟；反過來，Kotlin 版改了行為，或查到哪一家 API 的新事實時，檢查同一列的 Swift 版與 `docs/adding-a-provider.md` 第 4 章那一家的欄位。決定不跟時在 proposal 寫明，兩版刻意不同的地方記在上面「和 Swift 版刻意不同的地方」。
  - 和 Swift 版各有一份、要一起改的內容：effort 的可用值（`LKAIEffort.kt` 的 KDoc 與「使用方式」的 effort 那一條，對應 `docs/adding-a-provider.md` 列出的 Swift 版位置）。

### 延後處理的事項

現在不處理、等觸發條件出現時再決定的事項：

| 事項 | 觸發條件 | 到時要決定的事 |
| --- | --- | --- |
| 只保住原始碼相容。新增欄位時給預設值，已經編譯好的取用端仍會找不到舊的建構子 | 出現第一個以 binary 發佈、依賴 lkaikit 的中介函式庫（例如共用模組），或發佈 1.0 | 保住 binary 相容的寫法，以及要不要啟用 KGP 的 ABI 檢查（實驗性功能，寫法到時再查） |
| 沒有在 Android 實機或模擬器上執行過：Android host test 是 JVM，取用端的檢查只做到編譯與 R8 | BuyLedger 的 Android 版第一次呼叫，或回報只在 Android 上發生的問題 | 要不要加 Android 的 instrumented test |
| CI 每個 PR 都跑一次沒有快取的 macOS job（PR #19 實測 6 分 26 秒） | 執行時間超過 20 分鐘 | 加不加快取、要不要改成依變更的路徑提早結束 |
| `HttpClientEngine` 在公開的建構子上 | Ktor 4.0 | 升 Ktor 的 major 版是破壞性發佈，要升 MINOR（見「自動發佈怎麼運作」的升級等級） |
| `kotlin-chat-client` spec 規定每次收集建立並關閉自己的 `HttpClient`，是實作方式；App 看得到的約定其實是 engine 不被關閉、App 在 engine 以外的設定不影響請求 | 量測後想重用 client | 先改 spec，再改實作 |

## 發佈

合併到 `main` 之後，`.github/workflows/kotlin-release.yml` 自動把新版本發佈到 Maven Central，不需要核准：**合併改到「會發版的檔案」的 PR，就是同意發佈**。Maven Central 上的版本不能覆蓋也不能刪除，發錯時只能再發一版。行為以 `docs/spectra/specs/kotlin-release-automation/spec.md` 為準。Swift 版的發版是另一個流程（`docs/releasing.md`），兩版的版號、tag 與 Release 互不影響。

### 自動發佈怎麼運作

- **會發版的檔案**：決定函式庫內容的檔案，清單是 `kotlin-release.yml` 的 `paths`：`lkaikit/src/` 的每個 `*Main` 資料夾、三個 Gradle script（`lkaikit/build.gradle.kts`、`build.gradle.kts`、`settings.gradle.kts`）、`gradle.properties` 與 `gradle/libs.versions.toml`。測試、README、CHANGELOG 與 Gradle wrapper 不在內，只改它們的合併不發佈。新增 `*Main` 資料夾時，`kotlin-release.yml`、`kotlin-release.sh` 與 `make-prompt.sh` 的三份清單要一起加，漏了時 `test-kotlin-release.sh` 會失敗。
- **版號**：`gradle.properties` 的 `VERSION_NAME` 加上 `kmp-<版號>` tag 與 GitHub Release，決定這次做什麼（job summary 的「計畫」）：

  | 目前版號的 tag 與 Release | 計畫 | 做什麼 |
  | --- | --- | --- |
  | 沒有 tag | `release-as-is` | 照原樣發佈目前的版號，不問 AI |
  | 有 tag，沒有 Release | `resume` | 上次沒有發佈完，從 tag 的 commit 接續 |
  | 都有，之後有會發版的檔案的變更 | `version-bump` | AI 判斷升級等級並撰寫 Release Notes，升版後發佈 |
  | 都有，之後沒有那種變更 | `nothing-to-release` | 不發佈，以成功結束 |

- **升級等級**：0.x 期間以下情況升 MINOR，其他升 PATCH。同樣的規則也寫在給 AI 的 `.github/scripts/release/prompts/kotlin-bump-level.md`，兩處要一起改。
  - 破壞公開 API，包括 `LKAIFinishReason`、`LKAIEffort` 新增值。
  - 提高取用端的最低需求：Kotlin 版本（klib 不向前相容，取用端要跟著升）、Ktor 的 major 版（`HttpClientEngine` 在公開的建構子上）、JVM 版本、`minSdk`，或移除 target。
- **順序**：`prepare` job 決定版號與 Release Notes；`publish` job 執行全部測試並試簽章 → 推送 `chore(kotlin): 版本號更新為 <版號>` commit（只有升版才有）與 `kmp-<版號>` tag → 上傳並等 Maven Central 回報已發佈 → 建立 GitHub Release（不標成 Latest，repo 的 Latest 是 Swift 版的）。升版時 Release Notes 同時加進 `CHANGELOG.md`。
- **時間**：`0.1.0`（2026-12-23）從合併到完成 14 分鐘，其中 `publish` 13 分鐘；上傳之後約 6 分鐘，`repo1.maven.org` 就查得到。
- **AI 的供應商**：和 Swift 版共用同一組 repository 變數與 secret，設定與 fallback 的規則見 `docs/releasing.md` 3.5。Anthropic 以短期的 access token 執行，只有 `prepare` 能換取；換發失敗時什麼都還沒有發佈，處理方式見 `docs/releasing.md` 4.1。

### 合併之前

1. **確認會不會發佈**，並在請 owner 同意合併時寫明：這次合併會不會發佈 Kotlin 版、大概是哪個版號，以及發佈之後不能撤回。PR 改到的會發版的檔案：

   ```bash
   git fetch origin
   git diff --name-only origin/main...HEAD -- ':(glob)kotlin/lkaikit/src/*Main/**' kotlin/lkaikit/build.gradle.kts \
     kotlin/build.gradle.kts kotlin/settings.gradle.kts kotlin/gradle.properties kotlin/gradle/libs.versions.toml
   ```

2. **想先看版號與 Release Notes 時，在本機試跑**：在 repo 的根目錄執行，只讀已經 commit 的內容，不改任何東西。計畫是 `version-bump` 時會呼叫 AI、產生費用；合併時 AI 會重新回答，結果可能不同。`gh` 的登入、金鑰的環境變數與指定模型的方式和 Swift 版相同，見 `docs/releasing.md` 3.4。

   ```bash
   git fetch --tags origin
   swift build -c release --product lkai
   PATH="$(swift build -c release --product lkai --show-bin-path):$PATH" bash .github/scripts/release/kotlin-release.sh prepare
   ```

   合併之後要試跑時改用 `gh workflow run kotlin-release.yml -f dry_run=true`，它看的是 `main`。

3. **和 Swift 版對帳**：PR 移植了 Swift 版的變更時，列出移植基準之後 Swift 版共同流程與三家供應商的變更，逐一確認 Kotlin 版已經跟上，或決定不跟（記在 change 的 proposal），再更新「開發規範」的移植基準。

   ```bash
   git log --oneline <移植基準的 tag>..origin/main -- Sources/LKAICore Sources/LKAIAnthropic Sources/LKAIOpenAI Sources/LKAIGemini \
     docs/spectra/specs/chat-client docs/spectra/specs/anthropic-provider docs/spectra/specs/openai-provider docs/spectra/specs/gemini-provider
   ```

### 指定版號

要自己決定版號或 Release Notes 時（例如 AI 可能判斷錯等級、要發 1.0，或要寫升級說明），在同一個 PR：

- 把 `gradle.properties` 的 `VERSION_NAME` 改成新版號（`MAJOR.MINOR.PATCH`，沒有 `v` 前綴，要比現有的 `kmp-` tag 都大）。
- 在 `CHANGELOG.md` 最上面的版號之前加 `## <版號>` 的條目，它就是 GitHub Release 的內容。條目裡的標題用 `### `，不能有以 `## ` 開頭的行。

合併後計畫是 `release-as-is`，照原樣發佈，不問 AI。沒有寫條目時 `prepare` 失敗，什麼都不會發佈。

### 失敗時怎麼接續

看 job summary 的「失敗的步驟」與 log 的 `::error::`。修正原因之後**重新開始一次執行**：`gh workflow run kotlin-release.yml`。不要用「Re-run failed jobs」，它會沿用舊的計畫；tag 已經推送時會直接失敗。

| 失敗的時間 | 留下的狀態 | 重新執行時 |
| --- | --- | --- |
| `prepare` 的任何一步 | 沒有改變 | 重新判斷計畫 |
| `publish` 的「推送」與之前：缺少憑證、內容過期、版號已經在 Maven Central 上、測試或簽章失敗、推送被拒絕 | 沒有改變 | 重新判斷計畫。內容過期時，造成過期的那次合併自己會觸發一次執行，不必手動重跑 |
| 上傳到 Maven Central | 有版號 commit 與 tag，沒有 Release | `resume`：從 tag 的 commit 上傳，再建立 Release |
| 建立 Release | 已經發佈，只缺 Release | `resume`：略過上傳，只建立 Release |
| 開始下一次執行 | 接續的那一版已經完成，之後的變更還沒發佈 | `version-bump` |

- `main` 在測試期間有新的 commit 時（例如 Swift 版的版號 commit），`publish` 會自己重試，最多推送三次。反過來，Kotlin 版的推送也可能讓正在執行的 Swift 發版被拒絕，處理方式見 `docs/releasing.md` 4.1。
- 上傳成功、但等不到 Maven Central 回報已發佈時：先到 Central Portal 的 Deployments 看結果。已經發佈、但 `repo1.maven.org` 還查不到時，等查得到之後再重新執行；太早執行會再上傳一次，被 Central 以版本已經存在拒絕。
- **tag 曾經刪除重打**、上傳又因為版本已經存在而失敗時，不要重新執行：Maven Central 上是修正前的內容，重新執行卻會把新的 tag 當成已經發佈。刪除那個 tag，依「指定版號」改用更大的版號。
- 這個版號一直發不出去、內容要改時：先到 Central Portal 的 Deployments 確認這個版號沒有發佈、也沒有還在發佈中的 deployment（只看 `repo1.maven.org` 不夠，剛發佈的版本要等一段時間才查得到），刪除 `kmp-<版號>` tag（`git push origin :refs/tags/kmp-<版號>`，本機也有時加上 `git tag -d kmp-<版號>`），以 PR 修正。下一次執行照原樣發佈同一個版號。
- 訊息是「Maven Central 已經有 <版號>，但 remote 沒有 tag」時：那個版號已經發佈過，內容不能換。依「指定版號」改用更大的版號，並在 CHANGELOG 說明。
- 報告的備註寫著上一版沒有 Release 時：上一版還沒發佈完成，就先合併了自己指定的新版號，之後的自動執行不會再處理上一版。決定放棄那一版時不用做任何事。要補發時先到 Central Portal 確認它有沒有發佈：還沒有時，取出它的 tag（`git fetch --tags origin`，再 `git checkout kmp-<上一版>`），依「手動發佈」的第 3、4 步上傳並建立 Release；已經有時只做第 4 步。
- 已經發佈、只有說明寫錯時：修改 GitHub Release 與 `CHANGELOG.md`，不會再發佈一次。
- 要停用時：`gh workflow disable kotlin-release.yml`，恢復時把 `disable` 換成 `enable`，再手動執行一次。

### 一次性準備（owner）

1. 以 GitHub 帳號登入 [Central Portal](https://central.sonatype.com/)，`io.github.leoho0722` 命名空間會自動驗證，再產生 user token（不是登入的帳號密碼）。
2. 建立 GPG 金鑰（`gpg --full-generate-key`），把公鑰上傳到 Central 支援的 keyserver（`keyserver.ubuntu.com`、`keys.openpgp.org` 或 `pgp.mit.edu`）：

   ```bash
   gpg --keyserver keyserver.ubuntu.com --send-keys <金鑰 ID>
   ```

3. 在 GitHub 的 Settings → Environments 建立 `maven-central`：Deployment branches 只允許 `main`，不設定 required reviewers（設定了就會停下來等核准）。
4. 在這個 environment 設定四個 secret，**不要**放在 repository secrets：environment 的 secret 只有 `main` 的執行讀得到，repository secrets 任何分支上的 workflow 都讀得到。每個指令執行後再貼上值，值不會留在 shell 的歷史紀錄：

   ```bash
   gh secret set MAVEN_CENTRAL_USERNAME --env maven-central           # user token 的 username
   gh secret set MAVEN_CENTRAL_PASSWORD --env maven-central           # user token 的 password
   gpg --armor --export-secret-keys <金鑰 ID> | gh secret set SIGNING_IN_MEMORY_KEY --env maven-central
   gh secret set SIGNING_IN_MEMORY_KEY_PASSWORD --env maven-central   # GPG 金鑰的密碼
   ```

更換 token 或金鑰時重做對應的步驟。確認設定：`gh secret list --env maven-central` 列出四個名稱，`gh secret list` 沒有它們。

### 手動發佈（備案）

GitHub Actions 不能用時，owner 可以在自己的 Mac 上發佈。順序和自動發佈相同，先推送 tag 再上傳：

1. 以 PR 依「指定版號」改好版號與 CHANGELOG 並合併。`kotlin-release.yml` 還啟用時，合併就會自動發佈，所以要先停用它。
2. 到 Central Portal 的 Deployments 確認這個版號沒有發佈過，也沒有還在發佈中的 deployment。接著取得 `main` 最新的 commit，在上面打 tag 並推送：

   ```bash
   git checkout main && git pull
   git tag kmp-<版號>
   git push origin kmp-<版號>
   ```

3. 在 `kotlin/` 發佈。user token 寫在 `~/.gradle/gradle.properties` 的 `mavenCentralUsername` 與 `mavenCentralPassword`；簽章金鑰只在這一次以環境變數傳入，不寫進檔案：

   ```bash
   read -rs SIGNING_PASSWORD   # 輸入 GPG 金鑰的密碼，不顯示在畫面上
   ORG_GRADLE_PROJECT_signingInMemoryKey="$(gpg --export-secret-keys --armor <金鑰 ID>)" \
   ORG_GRADLE_PROJECT_signingInMemoryKeyPassword="$SIGNING_PASSWORD" \
     ./gradlew :lkaikit:publishAndReleaseToMavenCentral
   unset SIGNING_PASSWORD
   ```

   改用 `publishToMavenCentral` 時只上傳，之後到 Central Portal 的 Deployments 確認內容再按 Publish。

4. 確認 Maven Central 上下載得到之後，以 CHANGELOG 的條目建立 Release：`gh release create kmp-<版號> --verify-tag --latest=false --title kmp-<版號> --notes-file <檔案>`。沒有 Release 時，下一次自動執行會以為還沒有發佈完，計畫是 `resume`。

發佈到 Central 的 task 都先執行 `checkReleaseState`（在任何測試之前），再執行 `check`，以下任何一種情況都在上傳之前失敗：

- 工作目錄有修改或沒有追蹤的檔案。
- `HEAD` 不在 origin 的 `main` 的歷史中。
- `VERSION_NAME` 不是 `MAJOR.MINOR.PATCH`，或生效的值和 `gradle.properties` 的不同（例如加了 `-PVERSION_NAME`）。
- origin 上沒有 `kmp-<版號>` tag，或它不是指向 `HEAD`。
- 任何測試失敗，或沒有簽章金鑰（`publishToMavenLocal` 沒有金鑰時略過簽章）。
