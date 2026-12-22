# LKAIKit（Kotlin）

LKAIKit 的 Kotlin Multiplatform 版：和 Swift 版相同的一組和供應商無關的對話介面，加上 Anthropic 的串流 client。程式全部寫在 common，Android、JVM 與 iOS 的行為相同。目前只有 Anthropic；OpenAI、Gemini、Codex 與 `lkai` 只在 Swift 版。

Kotlin 版有自己的版號與發佈方式：版號寫在 `kotlin/gradle.properties` 的 `VERSION_NAME`，發佈到 Maven Central，和 Swift 版的 `LKAIKitInfo.version` 無關。Kotlin 版的任何變更都不會觸發 Swift 版的發版。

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

只要 `mavenCentral()`，不需要任何憑證。座標只寫根 artifact `io.github.leoho0722:lkaikit`，Gradle 依 target 選平台的 artifact。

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
            implementation("io.github.leoho0722:lkaikit:0.1.0")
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
    implementation("io.github.leoho0722:lkaikit:0.1.0")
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
- **log 與重送**：engine 層的設定一樣作用在這個函式庫的請求。例如 OkHttp 的 `HttpLoggingInterceptor` 在 `HEADERS` 以上的等級會印出 `x-api-key` 與對話內容；自己加的重送 interceptor 會讓同一個請求送出不只一次，每次都計費。
- **轉址**：不要在 OkHttp engine 的 `config {}` 打開轉址（`followRedirects(true)`）：Anthropic 的端點不會轉址，函式庫在 Ktor 這一層關閉轉址，收到 3xx 時以 `LKAIException.InvalidResponse` 失敗；engine 自己跟隨轉址時，`x-api-key` 會被送到新的位置。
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
- `effort` 有七個值：`NO_REASONING`、`MINIMAL`、`LOW`、`MEDIUM`、`HIGH`、`XHIGH`、`MAX`。沒給時不送 effort，由服務套用模型的預設值；思考與推理的 token 算在 `maxOutputTokens` 內。client 照原樣送出，服務不接受時收到 `LKAIException.InvalidRequest`，`developerMessage` 是服務的原文；依 2026-12-05 的查證，Anthropic 不接受 `NO_REASONING` 與 `MINIMAL`。
- 請求在收集時、送出前檢查：模型是空字串、沒有任何訊息，或 `maxOutputTokens` 小於 1 時，丟出 `LKAIException.InvalidRequest`，不送出請求。
- 金鑰只放在 `x-api-key` 標頭，不出現在網址、`toString()` 與錯誤訊息；client 只把金鑰保存在記憶體。金鑰含有可見 ASCII（U+0021 到 U+007E）以外的字元時（例如結尾多了 LF 或空白），收集時丟出沒有 `cause` 的 `InvalidApiKey`，不送出請求：Ktor 與 OkHttp 檢查標頭值時丟出的例外訊息含有整個值，不先擋下的話金鑰會進到錯誤的 `cause`。`LKAIChatRequest`、`LKAIMessage`、`TextDelta` 與 `LKAIChatResponse` 的 `toString()` 只列出文字長度，不含對話內容。
- 錯誤的 `message` 是每個種類固定的英文，不含金鑰、網址、服務的技術文字或拒答原因，可以寫進 log。只記錄 `message` 或 `toString()`，不要把整個例外交給 log（例如 `Log.e(tag, "...", e)`）：stack trace 會連 `cause` 的文字一起印出。細節放在各種類的欄位：
  - `Transport` 的 `cause` 是 engine 原本的例外，它的文字可能含端點網址（固定的 `https://api.anthropic.com/v1/messages`，不含金鑰與查詢參數），記錄 log 時不要直接印出 `cause` 的文字。
  - `Refused` 的 `detail` 可能是模型寫的說明，會引用使用者的內容，記錄 log 時比照使用者的內容處理。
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
| `LKAIFinishReason` | `COMPLETED`、`MAX_OUTPUT_TOKENS`（用完 `maxOutputTokens`）、`CONTEXT_WINDOW_EXCEEDED`（生成中塞滿 context window） |
| `LKAIUsage` | `inputTokens`、`outputTokens`、`cachedInputTokens`、`reasoningOutputTokens`（後兩項沒有回報時 `null`） |
| `LKAIException` | 所有失敗的共同父類別，種類見下表 |

套件 `io.github.leoho0722.lkaikit.anthropic`：

| 型別 | 內容 |
| --- | --- |
| `LKAnthropicClient(apiKey: String, engine: HttpClientEngine)` | Anthropic Messages API 的串流 client：端點 `https://api.anthropic.com/v1/messages`、`anthropic-version: 2026-10-21`，與 Swift 版相同 |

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
- **不跟隨轉址**：Swift 版的 `URLSession` 預設會跟隨轉址；Kotlin 版收到 3xx 時以 `InvalidResponse` 失敗。
- **先檢查金鑰的字元**：Kotlin 版在送出前拒絕含有可見 ASCII 以外字元的金鑰（`InvalidApiKey`）；Swift 版照原樣交給 `URLSession`。
- **逾時的預設值**：兩版都不自己設定逾時。Swift 版與 Kotlin 的 Darwin engine 是 Apple 的 60 秒；Android 與 JVM 用的 OkHttp engine 預設是 10 秒，要由 App 調整（見「engine 的設定」）。
- **結束原因是 enum**：Swift 版的 `LKAIFinishReason` 標 `@nonexhaustive`，新增 case 不破壞 App；Kotlin 版是一般 `enum class`，新增值會讓沒寫 `else` 的 `when` 編譯失敗，所以新增值時升 MINOR。不改成抽象類別的理由見 `add-android-library` 的 design。
- **沒有拒答備援**：Swift 版 `LKAnthropicClient` 的 `refusalFallback` 沒有移植，拒答一律以 `Refused` 丟出。
- **命名**：照 Kotlin 慣例，`LKAIChatClientProtocol` 叫 `LKAIChatClient`、`LKAIError` 叫 `LKAIException`，縮寫只大寫第一個字母（`InvalidApiKey`），enum 的值用大寫底線（`MAX_OUTPUT_TOKENS`）；`invalidRequest` 的 `message` 叫 `developerMessage`，因為 `Throwable.message` 已經有其他用途。

## 開發

需要 macOS（iOS 的 target 只能在 macOS 編譯與測試）、JDK 17 以上、Android SDK（platform 37 與 Build Tools，缺少的由 AGP 自動下載）與 Xcode 27。Android SDK 的位置由環境變數 `ANDROID_HOME`，或 git 忽略的 `kotlin/local.properties` 的 `sdk.dir` 指定。以下指令都在 `kotlin/` 執行：

```bash
./gradlew check                              # JVM、Android host 與 iOS 模擬器的測試
./gradlew :lkaikit:jvmTest --tests 'io.github.leoho0722.lkaikit.anthropic.LKAnthropicClientStreamTest'   # 只跑 JVM 的一個類別
./gradlew :lkaikit:publishToMavenLocal       # 發佈到本機的 ~/.m2，不需要憑證，也不簽章
```

實際呼叫 Anthropic API 的測試（`LKAnthropicClientLiveTest`）會產生費用，只在測試程序讀得到 `LKAI_ANTHROPIC_API_KEY` 時呼叫；沒有時 JVM 與 Android host 顯示為略過，iOS 直接結束、不呼叫 API。iOS 模擬器的測試程序只收到 `SIMCTL_CHILD_` 開頭的環境變數（去掉前綴後的名稱），所以三個 target 都要跑時兩個都要設：

```bash
xcrun simctl boot <模擬器的 UDID>   # UDID 見 xcrun simctl list devices available
LKAI_ANTHROPIC_API_KEY=<金鑰> SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY=<金鑰> \
  ./gradlew -Plkaikit.iosSimulatorDevice=booted check
xcrun simctl shutdown <模擬器的 UDID>
```

- iOS 的實際 API 測試要在開機的模擬器執行，並以 Gradle property `lkaikit.iosSimulatorDevice` 指定那台模擬器（UDID，或 `booted`）：KGP 預設以 `simctl spawn --standalone` 在沒有開機的模擬器執行測試，這種程序無法驗證任何 TLS 憑證，Darwin engine 會回報 `NSURLErrorDomain` 的 -1202 或 -1200，測試以 `Transport` 失敗。沒有指定時照 KGP 的預設，`./gradlew check` 與 CI 不需要先開機。
- 不需要 `--rerun`：金鑰不是測試 task 的輸入，所以兩個環境變數任一個有值時，`lkaikit/build.gradle.kts` 讓所有測試 task 不追蹤狀態，每次都執行、結果也不存進 build cache。沒有金鑰時照常可能是 `UP-TO-DATE` 或 `FROM-CACHE`。
- 不開啟 Gradle 的 configuration cache（`gradle.properties`）：Kotlin/Native 的測試 task 在設定階段讀取全部的環境變數，開啟後金鑰可能被寫進 `.gradle` 的快取檔案。
- CI：每個 PR 由 `.github/workflows/kotlin.yml` 在 `xcode-27` runner 以 JDK 17 執行 `./gradlew check :lkaikit:compileKotlinIosArm64`（`iosArm64` 只能在實機執行，沒有測試，`check` 也不編譯它），不提供任何金鑰。

### 開發規範

- 程式寫在 `commonMain`。平台的 source set 只放 common 做不到的部分（目前只有「哪些例外算連線失敗」的 `actual`）；main 的 source set 不用 `android.*` 與 `java.net.http`。
- 命名：與供應商無關的型別是 `LKAI<名稱>`，供應商的型別是 `LK<供應商><名稱>`（例如 `LKAnthropicClient`），放在 `io.github.leoho0722.lkaikit.<供應商>` 套件。以 explicit API 模式編譯，公開宣告一律寫明可見度；只給函式庫自己用的宣告是 `internal`。
- 之後可能新增種類的型別（`LKAIException`、`LKAIChatStreamEvent`）是建構子為 `internal` 的抽象類別，不用 `sealed`：`sealed` 讓 App 的 `when` 不寫 `else` 也能編譯，之後新增種類就會破壞 App。公開的值型別用一般 `class`、自己實作 `equals`、`hashCode`、`toString`，不用 `data class`；新增欄位時加在建構子最後並給預設值，並在 `LKAIValueTypesTest` 的等值測試加一個只差那個欄位的值。預設值只保住原始碼相容：已經編譯好的取用端會找不到舊的建構子，處理的時機見「延後處理的事項」。
- 固定的值集合（`LKAIFinishReason`、`LKAIEffort`）用 `enum class`。新增值時升 MINOR，並在 `kotlin/CHANGELOG.md` 標明；不改成抽象類別。
- `LKAIChatClient` 新增成員時一定要有預設實作：App 會實作它當測試替身，沒有預設實作的新成員會破壞 App 的替身。
- 套件的依賴方向：`io.github.leoho0722.lkaikit` 不匯入任何供應商的套件，供應商的套件之間也不互相匯入，和 Swift 版的 target 相同。
- 測試放在 `commonTest`，以 Ktor 的 `MockEngine` 執行，不連網；測試函式以中文命名「受測對象_情境_預期結果」（例如 `stream_要求只回一個詞_以完成結束且文字不為空`），上方依 spec 加 `// spectra-scenario: <capability> / <情境>`。
- 行為以 spec 為準：`docs/spectra/specs/` 的 `kotlin-chat-client`、`kotlin-anthropic-provider` 與 `kotlin-library`。
- 發佈的檢查：`lkaikit/build.gradle.kts` 以 Gradle 的型別 `PublishToMavenRepository` 認上傳的 task，讓它們依賴 `checkReleaseState` 與 `check`。升級 `com.vanniktech.maven.publish`、KGP 或 Gradle 之後，對 `publishToMavenCentral` 與 `publishAndReleaseToMavenCentral` 各執行一次 `--dry-run`，確認 `checkReleaseState` 排在每個測試 task 與所有上傳之前，`publishToMavenLocal` 不含它；plugin 改成不用這個型別上傳時，改寫 build script 的那一段。
- **和 Swift 版同步**：Kotlin 版是 Swift 版的移植，兩版各以自己的 spec 為準，一邊改了另一邊不會自動跟著改。
  - 移植基準：0.1.0 移植自 Swift 版 `0.3.1`（tag `0.3.1`，commit `0ac2374`）的 `LKAICore` 共同流程與 `LKAIAnthropic`。每次發佈的第 1 步對帳後更新這一行，寫明對應到 Swift 版的哪一版。
  - Swift 版改了共同流程或 Anthropic 的行為（spec 或 `Sources/LKAICore`、`Sources/LKAIAnthropic` 的程式）時，檢查 Kotlin 版要不要跟；反過來，Kotlin 版改了行為或查到 Anthropic API 的新事實時，檢查 Swift 版與 `docs/adding-a-provider.md` 第 4 章 Anthropic 那一欄。決定不跟時在 proposal 寫明，兩版刻意不同的地方記在上面「和 Swift 版刻意不同的地方」。
  - 和 Swift 版各有一份、要一起改的內容：effort 的可用值（`LKAIEffort.kt` 的 KDoc 與「使用方式」的 effort 那一條，對應 `docs/adding-a-provider.md` 列出的 Swift 版位置）。

### 延後處理的事項

現在不處理、等觸發條件出現時再決定的事項（來源：`add-android-library` 的審查）：

| 事項 | 觸發條件 | 到時要決定的事 |
| --- | --- | --- |
| 只保住原始碼相容。新增欄位時給預設值，已經編譯好的取用端仍會找不到舊的建構子 | 出現第一個以 binary 發佈、依賴 lkaikit 的中介函式庫（例如共用模組），或發佈 1.0 | 保住 binary 相容的寫法，以及要不要啟用 KGP 的 ABI 檢查（實驗性功能，寫法到時再查） |
| 沒有在 Android 實機或模擬器上執行過：Android host test 是 JVM，取用端的檢查只做到編譯與 R8 | BuyLedger 的 Android 版第一次呼叫，或回報只在 Android 上發生的問題 | 要不要加 Android 的 instrumented test |
| CI 每個 PR 都跑一次沒有快取的 macOS job（PR #19 實測 6 分 26 秒） | 執行時間超過 20 分鐘 | 加不加快取、要不要改成依變更的路徑提早結束 |
| 共同流程的測試都透過 `LKAnthropicClient` 執行；Swift 版用 `LKAICoreTests` 自己的替身 | 新增第二家供應商 | 共同流程的測試改用假的供應商，並以 `grep` 檢查套件的依賴方向（見「開發規範」） |
| 實際 API 測試的金鑰名稱寫死在兩處：`lkaikit/build.gradle.kts` 判斷要不要讓測試 task 每次都執行的兩個名稱，與三個平台的 `LKAILiveTestSupport` | 新增第二家供應商 | 改成比對樣式（名稱含 `LKAI_` 且以 `_API_KEY` 結尾），新的金鑰設定時測試 task 也每次都執行 |
| 兩版同步的義務寫在四處：`AGENTS.md`、`docs/adding-a-provider.md` 第 1 章、`docs/spectra/config.yaml` 的 context 與本檔的「開發規範」，觸發條件只列出共同流程與 Anthropic | Kotlin 版新增第二家供應商 | 四處的觸發條件都加上那一家，或改成都指向本檔的一份清單 |
| `HttpClientEngine` 在公開的建構子上 | Ktor 4.0 | 升 Ktor 的 major 版是破壞性發佈，依「每次發佈」第 1 步升版號 |
| `kotlin-anthropic-provider` spec 規定每次收集建立並關閉自己的 `HttpClient`，是實作方式；App 看得到的約定其實是 engine 不被關閉、App 在 engine 以外的設定不影響請求 | 量測後想重用 client | 先改 spec，再改實作 |

## 發佈（owner）

發佈與推送 tag 都由 owner 在自己的 Mac 上進行（iOS 的 klib 只能在 macOS 編譯），每次都要 owner 明確同意。憑證與簽章金鑰只放在 repo 以外的地方，repo 與 CI 都沒有。同一個版號在 Maven Central 只能發佈一次，不能覆蓋。

### 一次性準備

1. 以 GitHub 帳號登入 [Central Portal](https://central.sonatype.com/)，`io.github.leoho0722` 命名空間會自動驗證。
2. 在 Central Portal 產生 user token（不是登入的帳號密碼），寫進 `~/.gradle/gradle.properties`：

   ```properties
   mavenCentralUsername=<user token 的 username>
   mavenCentralPassword=<user token 的 password>
   ```

3. 建立 GPG 金鑰（`gpg --full-generate-key`），把公鑰上傳到 Central 支援的 keyserver（`keyserver.ubuntu.com`、`keys.openpgp.org` 或 `pgp.mit.edu`）：

   ```bash
   gpg --keyserver keyserver.ubuntu.com --send-keys <金鑰 ID>
   ```

### 每次發佈

1. 開一個 PR 合併到 `main`，內容有三件事：
   - 在 `kotlin/gradle.properties` 改 `VERSION_NAME`（格式 `MAJOR.MINOR.PATCH`，沒有 `v` 前綴）。0.x 期間以下情況升 MINOR，其他升 PATCH：
     - 破壞公開 API，包括 `LKAIFinishReason`、`LKAIEffort` 新增值。
     - 提高取用端的最低需求：Kotlin 版本（klib 不向前相容，取用端要跟著升）、Ktor 的 major 版（`HttpClientEngine` 在公開的建構子上）、JVM 版本、`minSdk`，或移除 target。
   - 在 `kotlin/CHANGELOG.md` 加這一版的條目，破壞性的變更與提高最低需求的地方標明。
   - 和 Swift 版對帳：列出移植基準之後 Swift 版共同流程與 Anthropic 的變更，逐一確認 Kotlin 版已經跟上，或決定不跟（記在 change 的 proposal），再更新「開發規範」的移植基準。

     ```bash
     git log --oneline <移植基準的 tag>..origin/main -- Sources/LKAICore Sources/LKAIAnthropic docs/spectra/specs/chat-client docs/spectra/specs/anthropic-provider
     ```

2. 取得 `main` 最新的 commit（`git checkout main && git pull`）。
3. 發佈。發佈到 Central 的 task 會先執行 `checkReleaseState`（在任何測試之前），再執行 `check`：工作目錄有修改或沒有追蹤的檔案、HEAD 不是 origin 上 `main` 最新的 commit（以 `git ls-remote` 直接問 origin）、`VERSION_NAME` 不是 `MAJOR.MINOR.PATCH`、生效的 `VERSION_NAME` 和 `gradle.properties` 的不同（例如加了 `-PVERSION_NAME`）、`kmp-<版號>` tag 已經存在（本機或 origin），或任何測試失敗時，在上傳之前失敗。簽章金鑰在發佈的那一次以環境變數傳入，不寫進檔案：`signingInMemoryKey` 是 `gpg --export-secret-keys --armor` 的整段輸出（從 `-----BEGIN PGP PRIVATE KEY BLOCK-----` 到 `-----END PGP PRIVATE KEY BLOCK-----`），匯出時 gpg 會詢問金鑰的密碼。

   ```bash
   read -rs SIGNING_PASSWORD   # 輸入 GPG 金鑰的密碼，不顯示在畫面上
   ORG_GRADLE_PROJECT_signingInMemoryKey="$(gpg --export-secret-keys --armor <金鑰 ID>)" \
   ORG_GRADLE_PROJECT_signingInMemoryKeyPassword="$SIGNING_PASSWORD" \
     ./gradlew :lkaikit:publishToMavenCentral
   unset SIGNING_PASSWORD
   ```

   `publishToMavenCentral` 只上傳，之後到 Central Portal 的 Deployments 確認內容再按 Publish；改用 `publishAndReleaseToMavenCentral` 時上傳後自動發佈。發佈到 Central 的 task 沒有簽章金鑰時會失敗，不會上傳沒有簽章的檔案；`publishToMavenLocal` 沒有金鑰時略過簽章。
4. 確認 Maven Central 上下載得到之後，在同一個 commit 打 `kmp-<版號>` tag 並推送：

   ```bash
   git tag kmp-0.1.0
   git push origin kmp-0.1.0
   ```

   `kmp-` 開頭的 tag 不是 Swift 版的版本 tag，SwiftPM 與 Swift 版的發版流程都不會讀它。`git show kmp-<版號>:kotlin/gradle.properties` 的 `VERSION_NAME` 要等於 tag 的版號。
