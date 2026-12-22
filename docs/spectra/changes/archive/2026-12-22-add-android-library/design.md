## Context

- **需求來源**：BuyLedger「遷移到 KMP」對話的派工（2026-12-22）。BuyLedger 3.0.0 改為 Kotlin Multiplatform，iOS 3.0.0 先上架，Android 之後以 3.0.0 上架並提供 AI 訂單摘要。BuyLedger iOS 以精確版本釘選 Swift 版 LKAIKit 0.1.0，之後也繼續用 Swift 版。
- **BuyLedger 要的行為**：Anthropic 串流對話（端點、`anthropic-version`、`x-api-key`、一律串流、請求含 model／user 文字訊息／maxOutputTokens）；事件對應 `textDelta` 與 `finished`（含結束原因）；錯誤統一成一個型別、種類對應 `LKAIError`；取消收集串流的 coroutine 時中斷 HTTP 並照 Kotlin 慣例傳遞 `CancellationException`；金鑰由呼叫端傳入、函式庫不儲存；金鑰與完整請求網址不得出現在 log 或錯誤訊息；HTTP 層可注入、沒有全域單例。
- **發佈的要求**：Maven Central、固定版本號、取用端不需要憑證（與 LeoKit Android 的方向相同，見 BuyLedger `14-android-app-foundation` 的 design「LeoKit 的取得方式」）。minSdk 不高於 31；Kotlin、AGP、compileSdk 要能被 BuyLedger Android 使用（預計 Kotlin 2.5；LeoKit Android 是 AGP 9.4.1、Kotlin 2.4.20、compileSdk 37）。BuyLedger 的共用網路模組 `:network` 預計用 Ktor（`15-android-feature-screens` 的 design）。
- **由 LKAIKit 決定**：純 Android 或 KMP、套件座標、模組切分、API 命名。第一版提案是 Kotlin/JVM 的 jar；使用者看過後在 2026-12-22 決定做成 KMP 函式庫（見「做成 Kotlin Multiplatform 函式庫，放在 repo 的 kotlin/ 資料夾」）。
- **查證結果（2026-12-22）**：
  - Maven Central 上的最新穩定版：Kotlin 2.5.0（2026-12-02 發佈）、Ktor 3.6.3、kotlinx-coroutines 1.11.0（1.12.0 只有 rc01）、kotlinx-serialization-json 1.13.0、`com.vanniktech:gradle-maven-publish-plugin` 0.37.0；Gradle 最新是 9.9.4。
  - Kotlin Multiplatform 的相容表：KGP 2.5.0 支援 Gradle 8.14–9.8.1、AGP 8.8.2–9.4.1、Xcode 27.0；KGP 2.4.20–2.4.21 只支援到 AGP 9.3.1 與 Xcode 26.4。Kotlin 2.5.0 的 What's new：Kotlin/Native 從 2.5.0 起支援 Xcode 27。
  - Kotlin 文件：AGP 9.0 以上時，KMP 的 Gradle plugin 不再相容 `com.android.library`，Android target 要改用 Android-KMP library plugin `com.android.kotlin.multiplatform.library`（需要 AGP 8.10.0 以上、KGP 2.0.0 以上）。Android 文件：設定寫在 `kotlin { android { namespace; compileSdk; minSdk } }`；host test 預設關閉，以 `withHostTest {}` 開啟，source set 叫 `androidHostTest`；產物是一般的 AAR，發佈走 KMP 的發佈流程。
  - AGP 9.4 的 release notes：最低 Gradle 9.6.0、JDK 17、SDK Build Tools 36.0.0，最高支援 API level 37。
  - Kotlin/Native 的 target 分級：`iosArm64`、`iosSimulatorArm64` 是 Tier 1（CI 會編譯並執行測試，提供編譯器版本之間的相容）。
  - Kotlin 的相容原則：klib 向後相容（新編譯器讀得了舊 klib），不保證向前相容；JVM 以外的平台即使把 language／API version 設低，取用端仍要用相同或更新的編譯器。JVM 的 metadata「盡量但不保證」能被下一版之前的編譯器讀取。
  - vanniktech plugin 文件：KMP 用 `configure(KotlinMultiplatform(javadocJar = JavadocJar.Empty(), sourcesJar = SourcesJar.Sources()))`；0.35.0 起支援 `com.android.kotlin.multiplatform.library`，用它時不傳第三個參數 `androidVariantsToPublish`。0.37.0 的最低需求是 JDK 17、Gradle 9.0.0、AGP 8.13.0、KGP 2.2.0，測試過的最高組合是 Gradle 9.7.0-milestone-1、AGP 9.4.0-alpha01、KGP 2.4.0。憑證是 Gradle property `mavenCentralUsername`、`mavenCentralPassword`（Central Portal 的 user token），簽章用 `signingInMemoryKey`、`signingInMemoryKeyPassword`，也可以用 `ORG_GRADLE_PROJECT_` 開頭的環境變數。
  - Ktor 3.6.3 的原始碼：
    - `HttpClient(engine)` 以 `manageEngine = false` 建立，`close()` 只結束 client 自己的 job 與 plugin，不關閉傳入的 engine；文件說明建立 `HttpClient` 不便宜，多次請求宜重用。
    - 轉址：Darwin engine 的 delegate 在 `willPerformHTTPRedirection` 回傳 `null`，`NSURLSession` 不會自己跟隨轉址；OkHttp engine 的預設設定是 `followRedirects(false)` 與 `followSslRedirects(false)`，用 `preconfigured` 傳入的 `OkHttpClient` 也會套上這兩項（App 在 engine 的 `config {}` 自己打開時除外）。轉址只由 Ktor 的 `HttpRedirect` 處理，所以 `followRedirects = false` 對這兩種 engine 有效。
    - 例外：`HttpRequestTimeoutException` 繼承 `kotlinx.io.IOException`（在 JVM 上就是 `java.io.IOException`）；Darwin engine 把 `NSURLErrorTimedOut` 轉成 `SocketTimeoutException`，其他 `NSError` 包成 `DarwinHttpRequestException`，兩者都繼承 `kotlinx.io.IOException`。
    - 取消：OkHttp engine 取消時呼叫 `Call.cancel()`；Darwin engine 在 call 的 job 以失敗或取消結束時呼叫 `NSURLSessionTask.cancel()`。
    - Ktor 3.4 起 `readUTF8Line` 已 deprecated，新的 `readLineStrict` 預設只認 LF 與 CRLF；`readAvailable(ByteArray)` 在通道結束時回傳 -1。
  - Ktor 文件：OkHttp engine 支援 Android 5.0 以上。`ktor-client-core-jvm` 3.6.3 的 POM 依賴 `kotlin-stdlib` 2.3.21 與 `kotlinx-coroutines-core-jvm` 1.11.0；`kotlinx-serialization-json-jvm` 1.13.0 依賴 `kotlin-stdlib` 2.4.10。
  - Kotlin 文件：`kotlin("test")` 在 JVM 預設解析成 JUnit 4 的 `kotlin-test-junit`，Kotlin/Native 內建實作。KGP 2.5.0 的原始碼：iOS 模擬器的測試以 `xcrun simctl spawn <裝置>` 執行，裝置預設取 `xcrun simctl list devices available` 中第一個可用的裝置；`xcrun simctl help spawn`：要傳進模擬器內程序的環境變數，必須在呼叫端加上 `SIMCTL_CHILD_` 前綴。
  - GitHub 的 `xcode-27` runner（runner-images 的 `xcode-27-arm64` README）：JDK 11、17（`JAVA_HOME_17_arm64`）、21（預設）、25；Android SDK 有 platform `android-37.0`、Build Tools 36.0.0 與 37.0.0，`ANDROID_HOME` 已設定；iOS 27.0–27.3 的模擬器（例如 iPhone 17）。
  - 本機：只有 JDK 25（Temurin），沒有安裝 Gradle 與 gpg；Xcode 27.3；模擬器有 iPhone 17 等；`~/Library/Android/sdk` 有 `licenses`，但沒有 `platforms`，也沒有設定 `ANDROID_HOME`。
- **現況**：本 repo 只有 Swift Package。Swift 的發版在 push 到 `main` 時執行，改到「不發版的檔案」以外的檔案就會發版；版本 tag 是 `MAJOR.MINOR.PATCH`，`release.sh` 只把名稱符合版號格式的 tag 當成版本 tag。

## Goals / Non-Goals

**Goals:**

- Android 模組（minSdk 31）與 KMP 專案的 common 程式碼都能以 `io.github.leoho0722:lkaikit:<版號>` 從 Maven Central 取用，不需要憑證。
- Anthropic 串流 client 的請求、事件、錯誤分類與 Swift 版一致；Kotlin 慣例的地方（`Flow`、取消、例外）照 Kotlin。每個 target 的行為相同。
- HTTP 層可注入，BuyLedger 的測試能用假串流驗證，也能驗證送出的請求。
- Swift 版的建置與測試不變；Kotlin 版的任何變更（包括它的 workflow、發版 script 與文件）都不發 Swift 的新版。
- 兩個實作之後要一起維護，所以 Kotlin 版的結構（共同流程、SSE 解析、供應商的事件對應）照 Swift 版切分，對照起來容易。

**Non-Goals:**

- 不移植 OpenAI、Gemini、Codex 與 `lkai`；BuyLedger 只用 Anthropic。之後要加時另開 change。
- 不移植 Anthropic 的拒答備援（`LKAnthropicRefusalFallback`）：beta 功能，BuyLedger iOS 關閉它，Haiku 5.5 也沒有伺服器端備援。
- 不提供錯誤的在地化說明；`LKAIException` 的訊息是英文，給 log 用，App 顯示給使用者的文字自己決定（BuyLedger 已經把錯誤對應成 App 自己的錯誤）。
- 不提供 iOS 或其他 Kotlin Multiplatform target；BuyLedger iOS 繼續用 Swift 版。
  - 這一條已由「提供 iOS target，只給 KMP 專案的 Kotlin 程式使用」取代，保留作為紀錄。
- 不輸出 Swift 或 Objective-C 能直接匯入的 framework（XCFramework、SwiftPM 的 binary target）：iOS target 只給 KMP 專案的 Kotlin 程式使用，Swift App 繼續用 Swift 版。
- 不提供 `iosArm64`、`iosSimulatorArm64`、`jvm`、Android 以外的 target（例如 `iosX64`、macOS、watchOS、JS、Wasm）；之後有取用端需要時再加，新增 target 不會破壞既有的取用端。
- 不在這個 change 做 CI 自動發佈，也不發佈第一版：自動化另開 change `automate-kotlin-release`，`0.1.0` 由它發佈（使用者 2026-12-22 決定）。在它完成之前，「發佈」決定的本機發佈方式仍然可用。
- 不做公開 API 的 binary 相容檢查工具（例如 ABI validation），0.x 期間以 `kotlin/CHANGELOG.md`（每次發佈的 PR 加一版的條目，破壞性變更標明）與 review 把關。

## Decisions

### 做成 Kotlin Multiplatform 函式庫，放在 repo 的 kotlin/ 資料夾

**Supersedes**: add-android-library / 做成 Kotlin/JVM 函式庫，放在 repo 的 android/ 資料夾

- 使用者在 2026-12-22 看過第一版提案（Kotlin/JVM 的 jar）後決定做成 KMP 函式庫。BuyLedger 3.0.0 本身是 KMP：做成 KMP 後，BuyLedger 共用模組的 `commonMain` 可以直接依賴 LKAIKit，不必只在 `androidMain` 使用。
- `kotlin/` 是獨立的 Gradle 專案（wrapper、`settings.gradle.kts`、version catalog），只有一個模組 `lkaikit`，套用 `org.jetbrains.kotlin.multiplatform` 與 `com.android.kotlin.multiplatform.library`，target 有四個：
  - Android：`namespace` 是 `io.github.leoho0722.lkaikit`，`compileSdk` 37，`minSdk` 31，產物是 AAR。AGP 9 起 KMP 不能再搭配 `com.android.library`，只能用 Android-KMP plugin。
  - JVM：Android 以外的 JVM（伺服器、CLI、桌面）可以使用，也是不需要 Android SDK 與模擬器、最快的測試環境；成本是多發佈一個 artifact。
  - `iosArm64`、`iosSimulatorArm64`：見「提供 iOS target，只給 KMP 專案的 Kotlin 程式使用」。
- `minSdk` 31：BuyLedger 與 LeoKit 都是 31，函式庫不用 Android API，之後調低不會破壞取用端。`compileSdk` 37：AGP 9.4 支援的最高 API level，與 LeoKit 相同。
- 資料夾叫 `kotlin/`：產物不只給 Android，`android/` 會讓人以為是 Android 專用。
- 考慮過的替代方案：
  - Kotlin/JVM 的 jar（第一版提案）：建置不需要 Android SDK 與 Xcode，但 KMP 專案只能在 `androidMain` 或 `jvmMain` 使用。使用者決定不採用。
  - 只有 Android 與 iOS、不含 JVM：少一個 artifact，但 JVM 的測試是開發時最快的回饋，非 Android 的 JVM 也用不到。不採用。
  - Android library（AAR，`com.android.library`）：只有 Android 能用。否決。

### 做成 Kotlin/JVM 函式庫，放在 repo 的 android/ 資料夾

- 這個決定已由「做成 Kotlin Multiplatform 函式庫，放在 repo 的 kotlin/ 資料夾」取代，以下是原本的內容，保留作為紀錄。
- `android/` 是獨立的 Gradle 專案（wrapper、`settings.gradle.kts`、version catalog），只有一個模組 `lkaikit`，套用 `org.jetbrains.kotlin.jvm`，產物是 jar。Android 模組可以直接依賴 JVM 函式庫（OkHttp、Retrofit 都是這種形式），jar 沒有 manifest，也就沒有 minSdk 的下限，minSdk 31 一定能用。
- 程式只用 Kotlin 標準函式庫、kotlinx-coroutines、kotlinx-serialization-json 與 Ktor client core；JDK 的類別只用到 Android 也有的例外型別（`java.io.IOException` 與 `java.nio.channels.UnresolvedAddressException`），不用 `java.net.http`。這條規則寫進 `android/README.md` 的開發規範，並由「以暫時的 Android 專案驗證 minSdk 31 取用」實際建置一次確認。
- 資料夾叫 `android/`：用途是給 Android，也和 LeoKit 的 `android/` 一致。
- 考慮過的替代方案：
  - Android library（AAR，AGP 9.4.1、compileSdk 37、minSdk 31，和 LeoKit 相同）：Android Lint 能檢查 API level，但建置與 CI 都需要 Android SDK，AGP、compileSdk 也多了要和 BuyLedger 對齊的版本；函式庫完全不碰 Android API，這些成本換不到東西。否決。
  - Kotlin Multiplatform（只開 `jvm()` target，日後可加 iOS）：common 程式碼保證不碰 JDK API，但發佈的產物多一層 Gradle module metadata 與 `-jvm` artifact，iOS 又明確繼續用 Swift 版，現在沒有第二個 target 的需求。否決；之後需要時，同一個座標可以改成 KMP 的根模組。

### 提供 iOS target，只給 KMP 專案的 Kotlin 程式使用

**Supersedes**: add-android-library / 不提供 iOS 或其他 Kotlin Multiplatform target；BuyLedger iOS 繼續用 Swift 版。

- target 有 `iosArm64` 與 `iosSimulatorArm64`：Kotlin/Native 的 Tier 1 target，涵蓋實機與 Apple Silicon Mac 上的模擬器。產物是 klib。
- 理由：KMP 專案的 `commonMain` 只能依賴支援它所有 target 的函式庫。BuyLedger 的共用模組有 iOS target，函式庫沒有 iOS target 時，BuyLedger 只能在 `androidMain` 使用，做成 KMP 的好處就沒有了；之後 BuyLedger 要在共用程式為 iOS 呼叫 AI 時，也不必再改發佈形式。
- iOS target 只給 KMP 專案的 Kotlin 程式使用，不輸出 Swift 能直接匯入的 framework。BuyLedger iOS 3.0.0 與其他 Swift App 繼續用 Swift 版（派工的說明），所以 iOS target 目前沒有實際呼叫 API 的取用端，正確性由 iOS 模擬器上的測試與實際 API 測試確認。
- 不加 `iosX64`（Intel Mac 的模擬器）：本機與 `xcode-27` runner 都是 Apple Silicon，沒有 Intel 的模擬器可以執行測試；BuyLedger 的共用模組若有 `iosX64`，回覆時會列出，需要時另開 change 新增。

### 單一模組 lkaikit，套件分 core 與 anthropic

- 一個模組、一個座標 `io.github.leoho0722:lkaikit`（KMP 的根 publication，Gradle 依 target 選平台的 artifact）。套件 `io.github.leoho0722.lkaikit` 放與供應商無關的型別與共同流程，`io.github.leoho0722.lkaikit.anthropic` 放 Anthropic。
- 程式碼全部放在 `commonMain`；平台的 source set 只放「連線失敗的例外」的 `actual`（見「連線失敗以 kotlinx.io.IOException 判斷，平台各自補上自己的例外」）。`jvmMain` 與 `androidMain` 各寫一份相同的一行實作，不另建 JVM 與 Android 共用的中間 source set：中間 source set 要手動設定 `dependsOn`，會關掉預設的 hierarchy template，換來的只是少一行重複。
- 共同流程（請求檢查、送出、錯誤分類、SSE 切行與解析）與 Swift 的 `LKAICore` 一樣只寫一份，以 `internal` 讓供應商使用；供應商只提供組請求、HTTP 錯誤分類與事件對應三件事，對應 Swift 的 `LKAIServerSentEventChatStreaming`。
- 理由：Swift 拆成多個 target 是為了 SwiftPM 的 `package` 存取層級；Kotlin 的 `internal` 以模組為界，拆模組會讓共同流程變成公開 API。單一模組讓公開 API 只有 App 用得到的型別。之後加供應商時放在同一個模組的新套件。
- 考慮過的替代方案：`lkaikit-core` 與 `lkaikit-anthropic` 兩個模組。共同流程要公開或加 opt-in 註記，BuyLedger 也要多寫一個依賴。否決。

### 命名照 Swift 版的前綴、照 Kotlin 的大小寫慣例

- 型別沿用前綴：非供應商的型別 `LKAI<名稱>`，供應商的型別 `LK<供應商><名稱>`（`LKAnthropicClient`），和 Swift 版與 LeoKit Android 一致。
- Swift 的 `LKAIChatClientProtocol` 在 Kotlin 叫 `LKAIChatClient`（Kotlin 的 interface 不加 Protocol）；錯誤型別叫 `LKAIException`（Kotlin 的例外以 Exception 結尾）。
- 縮寫照 Kotlin 的 coding conventions：兩個字母以上的縮寫只大寫第一個字母（`InvalidApiKey`、參數 `apiKey`），但 `LKAI` 前綴維持原樣。enum 的值用 `UPPER_SNAKE_CASE`（`COMPLETED`、`MAX_OUTPUT_TOKENS`、`NO_REASONING`）。
- Swift 的 `invoke(_:)` 在 Kotlin 也叫 `invoke`（不加 `operator`），兩邊對照時名稱相同。

### HTTP 層注入 Ktor 的 HttpClientEngine，每次收集建立並關閉自己的 HttpClient

- 公開的建構子是 `LKAnthropicClient(apiKey: String, engine: HttpClientEngine)`。App 決定 engine 的種類與設定（逾時、proxy、OkHttp 的 `preconfigured`、Darwin 的 `configureSession`）：Android 與 JVM 例如 `OkHttp.create()`，iOS 例如 `Darwin.create()`，測試傳 Ktor 的 `MockEngine`。函式庫不依賴任何 engine 的 artifact，也沒有全域單例。
- 每次收集串流時，以 `HttpClient(engine) { expectSuccess = false; followRedirects = false }` 建立一個不裝其他 plugin 的 client，請求結束（完成、失敗或取消）時以 `use` 關閉它；engine 由 App 擁有，函式庫不關閉。
- 理由：
  - 收 engine 而不是 App 的 `HttpClient`：App 的 client 可能裝了 `Logging`（會把 `x-api-key` 印進 log）、`HttpRequestRetry`（自動重送會重複計費）、`DefaultRequest` 或 `expectSuccess = true`（非 2xx 在讀到錯誤內容前就丟例外），都會改變這裡的行為或洩漏金鑰。收 engine 時這些都不會發生。
  - 每次收集建立 client：Ktor 對傳入的 engine 不做參照計數，client 不關閉時它的 job 會一直掛在 engine 底下；App（例如 BuyLedger iOS 的寫法）可能每次摘要建立一個 client，所以讓函式庫自己在每次請求結束時關閉，App 不必管 client 的生命週期。建立 client 的成本是裝預設 plugin（估計，沒有量測），相對於一次 AI 串流的時間可以忽略；之後要量測時，以同一個 engine 連續建立與關閉 1,000 次 client 的時間判斷。
  - 不跟隨轉址：Ktor 的轉址會把自訂標頭（`x-api-key`）帶到新的位置。Anthropic 的端點不會轉址，收到 3xx 時照預設分類成無法解讀的回應。OkHttp 與 Darwin engine 都把轉址交給 Ktor 處理（見 Context 的查證結果），所以 `followRedirects = false` 在兩種 engine 都有效；App 若在 OkHttp engine 的 `config {}` 自己打開 `followRedirects`，那是 App 的設定，`kotlin/README.md` 提醒不要這樣做。Swift 版的 `URLSession` 預設會跟隨轉址；Swift 版要不要跟進記在 `docs/adding-a-provider.md` 第 7 章（`URLSession` 轉址時會不會保留自訂標頭沒有查證，審查 fable S4）。
- 考慮過的替代方案：
  - 收 `OkHttpClient`：Android 最常見，但 iOS 沒有 OkHttp，讀串流也是 blocking I/O，取消要自己接 `call.cancel()`；BuyLedger 的網路層預計用 Ktor，engine 可以共用（`OkHttp.create { preconfigured = okHttpClient }`）。否決。
  - 收 App 的 `HttpClient`：見上面的理由一。否決。
  - 每個 `LKAnthropicClient` 持有一個 `HttpClient` 並實作 `AutoCloseable`：App 要記得關閉，忘了會讓 job 累積。否決。
- 逾時、log 與重送照 engine 的設定，函式庫不安裝 Ktor 的 `HttpTimeout`：和 Swift 版「逾時與連線設定由傳入的 `URLSession` 決定」相同，也不蓋過 App 在 engine 設的值。2026-12-22 審查（opus S7、fable W2）後實測：以本機的伺服器送出一個 SSE 事件後停 12 秒，OkHttp engine 照 OkHttp 的預設讀取逾時 10 秒，在 10.2 秒時以 `IOException`（`SocketTimeoutException`）失敗，函式庫回報 `Transport`；`config { readTimeout(60, TimeUnit.SECONDS) }` 時讀完整段。Darwin engine 只在安裝 `HttpTimeout` 時改 `NSURLRequest` 的逾時（Ktor 3.6.3 的 klib 中 `setupSocketTimeout` 以 `getCapabilityOrNull(HttpTimeoutCapability)` 判斷），沒有時是 Apple 的預設 60 秒。同一段 App 程式在 Android 的閒置逾時預設只有 iOS 的六分之一，所以 `kotlin/README.md` 寫明各 engine 的預設、建議 OkHttp 設 60 秒，並提醒 engine 層的 log interceptor 與重送一樣作用在這裡的請求。Anthropic 的串流會不會有超過 10 秒的空檔沒有查證。考慮過函式庫在自己的 client 裝 `HttpTimeout`、給和 Swift 版一致的閒置逾時：各 target 的行為相同，但會蓋過 App 在 engine 設的逾時，多半還要多一個建構子參數。否決，等 BuyLedger 實際遇到逾時再議。

### 串流是冷的 Flow，取消照 Kotlin 慣例傳遞

- `LKAIChatClient.stream(request): Flow<LKAIChatStreamEvent>` 是冷的 `Flow`：呼叫 `stream` 不送出請求，每次收集送出一次請求。Swift 版是呼叫 `stream(_:)` 時就送出，這是兩版刻意不同的地方，照 Kotlin 慣例。
- 依序交出 `TextDelta`，最後交出一次 `Finished` 後結束，並停止讀取回應（Ktor 在 `execute` 的區塊結束時取消回應）。
- 收集的 coroutine 被取消時，Ktor 的讀取丟出 `CancellationException`，`execute` 的區塊結束並取消底層的呼叫（OkHttp engine 是 `Call.cancel()`，Darwin engine 是 `NSURLSessionTask.cancel()`）；函式庫不攔截、不包裝 `CancellationException`，所以 Swift 的 `.cancelled` 沒有對應的 Kotlin 種類。
- Flow 的例外透明性：下游（收集端）在 `emit` 丟出的例外原樣往外傳，不分類成 `LKAIException`；只有送出請求與讀取回應時發生的例外會被分類。
- 實作用 `channelFlow`（`buffer(Channel.RENDEZVOUS)`，容量 0），不用 `flow {}`：2026-12-22 實作 2.3、2.4 時查 Ktor 3.6.3 的原始碼，`HttpStatement.execute` 的區塊在 iOS 會切換到 engine 的 dispatcher（Ktor 4.0 起所有平台都會），`flow {}` 不允許從其他 coroutine `emit`。收集端的程式在收集端自己的 coroutine 執行，丟出的例外不經過函式庫的 `try`／`catch`，送出請求與讀取回應的部分只會看到收集端失敗造成的取消。容量 0 讓收集端收下一個事件後才繼續讀取。
- 失敗時以錯誤關閉通道（`close(cause)`）並正常結束，不從 `channelFlow` 的區塊丟出：實測從區塊丟出時會立即取消收集端，收集端已經從通道拿到、還沒交出的 `TextDelta` 會被丟掉，「先交出文字再失敗」的情境不成立。取消時照常丟出 `CancellationException`。
- 收集的 coroutine 沒有取消、engine 卻丟出 `CancellationException`（例如 App 在請求進行中呼叫 `engine.cancel()`）時，分類成 `Transport`。依據是 Swift 版 `LKAIHTTPClient.makeError(from:)`：`URLError.cancelled` 只在 task 確實被取消時才算取消，其餘一律是傳輸錯誤。原樣丟出的話，收集端的 coroutine 會把它當成自己的取消而安靜地結束，App 收不到錯誤（審查 opus S1）。判斷方式是攔到例外後先 `ensureActive()`：收集端已經取消時丟出自己的取消，沒有取消時才分類。2026-12-22 以暫時的 JVM 測試實測（OkHttp engine 與 `MockEngine`，Darwin 沒有實測）：`engine.cancel()` 讓進行中的收集在 1 秒內以 `Transport` 結束；`engine.close()` 不中斷進行中的請求（OkHttp 照常讀到逾時）；關閉或取消之後再收集，一律以 `Transport`（`cause` 是 `CancellationException: Engine failed`）失敗。第二輪審查（opus S1）原本推測關閉後是 `ClientEngineClosedException`，實測不是；這種情況重試不會成功，由 README 說明，不另外分類：要分辨得先查 engine 的狀態，而 engine 的生命週期由 App 擁有。
- 只攔 `Exception`：`Error`（例如 `OutOfMemoryError`、`AssertionError`）原樣傳遞，不包成 `InvalidResponse`（審查 spectra-review 與 opus S2）。
- 不切換 dispatcher：Ktor 的請求與讀取都是 suspend，不會卡住呼叫端的執行緒；解析的工作量小。App 要換 dispatcher 時自己加 `flowOn`。
- `invoke(request)` 是 interface 的預設實作：收集 `stream`、串接文字，拿到 `Finished` 時回傳 `LKAIChatResponse`；沒有 `Finished` 就結束時丟出 `InvalidResponse("Stream ended before a finish event")`。

### 錯誤以 LKAIException 單一型別、巢狀子類別表示種類

- `LKAIException` 是所有錯誤的共同父類別，App `catch (e: LKAIException)` 就能接住所有錯誤；種類是巢狀子類別，欄位對應 Swift 的 associated value：

  | Swift `LKAIError` | Kotlin | 欄位 | `isRetryable` |
  | --- | --- | --- | --- |
  | `invalidAPIKey` | `LKAIException.InvalidApiKey` | 無 | false |
  | `permissionDenied` | `PermissionDenied` | 無 | false |
  | `rateLimited(retryAfter:)` | `RateLimited` | `retryAfter: Duration?` | true |
  | `quotaExceeded` | `QuotaExceeded` | 無 | false |
  | `serviceUnavailable(statusCode:retryAfter:)` | `ServiceUnavailable` | `statusCode: Int`、`retryAfter: Duration?` | true |
  | `invalidRequest(message:)` | `InvalidRequest` | `developerMessage: String?` | false |
  | `refused(detail:)` | `Refused` | `detail: String?` | false |
  | `cancelled` | 沒有（`CancellationException`） | — | — |
  | `transport(underlying:)` | `Transport` | `cause: Throwable`（`Throwable.cause`） | true |
  | `invalidResponse(reason:)` | `InvalidResponse` | `reason: String` | false |

- `Duration` 是 `kotlin.time.Duration`。`InvalidRequest` 的欄位不叫 `message`，因為 `Throwable.message` 已經有其他用途；它同時放服務的技術文字與請求檢查的訊息，所以叫 `developerMessage`。
- `Throwable.message` 是每個種類固定的英文說明，與 Swift 版的英文 `errorDescription` 相同，不含服務的技術文字、拒答原因、底層例外的文字或金鑰；細節只放在欄位裡。理由：App 常把 `e.message` 或 `toString()` 寫進 log，拒答原因與服務訊息可能引用使用者的內容。整個例外的 stack trace 會連 `cause` 的文字一起印出，所以 KDoc 與 `kotlin/README.md` 寫明不要把整個例外交給 log。
- 子類別的建構子是公開的，App 的測試可以建立任何種類來驗證自己的錯誤對應。

### 連線失敗以 kotlinx.io.IOException 判斷，平台各自補上自己的例外

- common 的共同流程把 `kotlinx.io.IOException` 分類成 `Transport`。它在 JVM 與 Android 上就是 `java.io.IOException`（涵蓋 OkHttp 的連線錯誤與 `SocketTimeoutException`），在 iOS 上涵蓋 Darwin engine 的 `DarwinHttpRequestException` 與 `SocketTimeoutException`；Ktor 的 `HttpRequestTimeoutException` 也是它的子類別。`kotlinx.io` 是 `ktor-client-core` 的 API 依賴，不另外宣告。
- 平台各自的部分以 `internal expect fun` 判斷：`jvmMain` 與 `androidMain` 另外把 `java.nio.channels.UnresolvedAddressException`（Ktor 的 CIO engine 解析不到網域時丟出，它不是 `IOException`）算成連線失敗，`iosMain` 沒有額外的型別。
- 收集端沒有取消時的 `CancellationException` 也分類成 `Transport`（見「串流是冷的 Flow，取消照 Kotlin 慣例傳遞」）。其他 `Exception`（不是 `LKAIException` 或上述型別）分類成 `InvalidResponse("Unexpected error: <類別的 simpleName>")`，`cause` 是原本的例外；`Error` 不分類。
- 考慮過的替代方案：在 common 以類別名稱字串比對 `UnresolvedAddressException`，不用 `expect`／`actual`。少幾個檔案，但編譯器檢查不到字串，拼錯或型別搬移時不會失敗，也要用到各平台支援程度不同的反射。否決。

### 送出前檢查金鑰的字元，含有可見 ASCII 以外的字元時丟出 InvalidApiKey

- 組請求時金鑰一律經過 core 的 `LKAIApiKey.headerValue()` 讀取，原始值是 `private`，其他程式讀不到（第二輪審查 fable S4：之後移植的供應商照 Swift 版直接讀原始值，就會繞過檢查）：每個字元都要在 U+0021 到 U+007E，否則丟出沒有 `cause` 的 `InvalidApiKey`，engine 收不到請求。這個檢查在請求檢查之後、engine 收到任何東西之前。空字串通過，由服務回答金鑰無效。
- 理由：Ktor 檢查標頭值時，U+0020 以下（tab 除外）的字元丟出 `IllegalHeaderValueException`，OkHttp 拒絕非 ASCII 的字元，兩者的例外訊息都含有整個值、OkHttp 也不遮蔽 `x-api-key`；原本這個例外被包成 `InvalidResponse` 的 `cause`，金鑰就出現在 App 可能寫進 log 的地方（審查 spectra-review W、opus W1）。2026-12-22 先寫的測試證實：結尾是 LF 的金鑰收到 `InvalidResponse`。從 App 的設定或剪貼簿貼上的金鑰常多一個 LF 或空白。
- 範圍放寬到可見 ASCII 而不只擋掉兩個函式庫會拒絕的字元：空白與 tab 兩個函式庫都接受，但 HTTP 會去掉值前後的空白，服務看到的金鑰和 App 給的不同；以一條規則擋下比較好懂。Anthropic 的金鑰只用可見 ASCII。
- 檢查放在 core，之後的供應商（例如以 `Authorization` 標頭送金鑰的）組請求時也經過它。
- 考慮過的替代方案：
  - 攔下 `IllegalHeaderValueException` 並丟掉 `cause`：OkHttp 在自己那一層以 `IllegalArgumentException` 拒絕，要依 engine 認得不同的例外，換 engine 就可能漏掉。否決。
  - 自動去掉前後的空白：會無聲改變 App 給的金鑰，Swift 版也不這樣做。否決。
- Swift 版沒有這項檢查；要不要跟進記在 `docs/adding-a-provider.md` 第 7 章，`kotlin/README.md` 列為刻意不同的地方。

### 不能窮舉的型別以 internal 建構子的抽象類別表示

- Swift 版把 `LKAIError` 與 `LKAIChatStreamEvent` 標成 `@nonexhaustive`，之後新增 case 不破壞 App。Kotlin 的 `sealed` 會讓 App 的 `when` 不寫 `else` 也能通過編譯，之後新增子類別就破壞 App。
- 所以 `LKAIException` 與 `LKAIChatStreamEvent` 是 `abstract class`，建構子是 `internal`：模組外不能再繼承，`when` 一定要寫 `else`，之後新增子類別不會破壞 App 的編譯。
- `LKAIFinishReason` 與 `LKAIEffort` 是 `enum class`（Kotlin 的慣例），文件註明之後可能新增值、`when` 請寫 `else`、儲存時存 `name` 不存 `ordinal`；新增值仍可能破壞沒寫 `else` 的 App，這種變更在 0.x 期間以 MINOR 升版。`LKAIMessageRole` 和 Swift 一樣不預期新增。`LKAIFinishReason` 不改成和 `LKAIException` 相同的抽象類別（第二輪審查 fable S1，原本列為延後決定）：等到 Swift 版新增結束原因時不會多出新的資訊，改型別的代價卻越晚越高（`entries`、`name`、`valueOf` 都會消失，連照文件寫了 `else` 的 App 也會壞）；新增值造成的是升版當下的編譯錯誤，不是執行期錯誤，現在唯一的取用端是 BuyLedger。
- 考慮過的替代方案：全部用 `sealed`。Kotlin 慣例，但每次新增種類都是破壞性變更，與 Swift 版的 API 演進規則不一致。否決。

### 公開的值型別用一般類別，文字表示不含對話內容

- `LKAIChatRequest`、`LKAIMessage`、`LKAIChatCompletion`、`LKAIUsage`、`LKAIChatResponse` 與事件的子類別是一般 `class`，自己實作 `equals`、`hashCode`、`toString`，不用 `data class`：Kotlin 的函式庫作者指引建議公開 API 避免 `data class`，新增欄位會改變 `copy` 與 `componentN`。新增欄位時加在建構子最後並給預設值，對應 Swift 的「`public init` 的新參數給預設值」。
- `toString` 不含對話內容：`LKAIChatRequest`、`LKAIMessage`、`LKAIChatStreamEvent.TextDelta`、`LKAIChatResponse` 只列出文字的長度，不列出文字本身。理由：BuyLedger 的提示詞含訂單與客戶資料，App 把請求或事件寫進 log 時不應該帶出這些內容。`LKAIChatCompletion`、`LKAIUsage` 沒有對話內容，照常列出全部欄位。
- `LKAnthropicClient` 的 `toString` 是 `LKAnthropicClient()`，不含金鑰與 engine；金鑰在內部以 `LKAIApiKey` 包起來，它的 `toString` 固定是 `LKAIApiKey(redacted)`，對應 Swift 的 `LKAIAPIKey`。

### JSON 以 kotlinx-serialization-json 的 JsonElement 組出與解析，不用編譯器 plugin

- 請求內容以 `buildJsonObject` 組出，回應以 `Json.parseToJsonElement` 解析後逐欄讀取，不套用 `kotlinx.serialization` 的編譯器 plugin；這些 API 在 common，每個 target 都一樣。
- 理由：不需要產生的序列化器，App 用 R8 縮減時不需要額外的 keep 規則；欄位缺少或型別不符時要不要算格式錯誤，由程式逐欄寫明，能照 Swift 版的解碼規則一條一條對齊（例如 `text_delta` 缺少 `text` 是格式錯誤、用量欄位是 null 視為沒有回報）。
- 考慮過的替代方案：`@Serializable` 的資料類別。寫起來短，但要多一個編譯器 plugin，也要另外確認嚴格程度與 Swift 的 `Decodable` 相同。否決。

### SSE 的切行與解析照 Swift 版移植

- 回應內容以 `ByteReadChannel.readAvailable(ByteArray)` 一段一段讀出，交給移植自 `LKAIHTTPLineSplitter` 的切行器：CR、LF、CRLF 都是行尾，收到 CR 就立即交出那一行；每行以 `commonMain` 自己寫的 `LKAIUtf8Decoder` 解碼。SSE 的欄位處理（`event`、`data`、註解行、冒號後只去掉一個空白、空行送出事件）移植自 `LKAIServerSentEventParser`。
- `LKAIUtf8Decoder` 照 Unicode 建議的做法（WHATWG Encoding Standard 的 UTF-8 decoder 也是這樣）：每段最長的無效片段（maximal subpart）換成一個 U+FFFD，結果與 Swift 的 `String(decoding:as: UTF8.self)` 相同。它只用 common 的 Kotlin，所以每個 target 與 Android 實機的結果都相同。
- 錯誤回應的內容最多讀 65,536 個位元組（64 KiB，與 Swift 版相同的估計值），以同一個解碼器解碼後交給供應商分類。
- 理由：Ktor 新的 `readLineStrict` 預設不認單獨的 CR，舊的 `readUTF8Line` 已經 deprecated；自己切行讓兩版對同一段位元組切出相同的行，測試資料可以照抄 Swift 版的。
- 考慮過的替代方案：common 的 `ByteArray.decodeToString()`。2026-12-22 實作 2.2 時實測：iOS 模擬器的結果與 Swift 相同，JVM 與 Android host 測試用的是 JDK（Temurin 25.0.3）的解碼器，它把編碼成 UTF-8 的 surrogate（例如 `ED A0 80`）整段換成一個 U+FFFD，Swift 與 iOS 換成三個；其他六種無效序列三個 target 相同。Android 實機用 ART 自己的解碼器，host 測試涵蓋不到。結果會因平台不同，與「每個 target 的行為相同」不符，使用者決定自己寫解碼器。否決。

### 只移植 Anthropic，不移植拒答備援

- 移植 Swift 版 `anthropic-provider` 中 BuyLedger 用得到、與拒答備援無關的部分：請求（含 `system` 與 `output_config.effort`）、文字、結束原因、用量、錯誤對應、回應的模型（只看 `message_start`）。
- 不送 `anthropic-beta`、不送 `fallbacks`，`content_block_start` 的 `fallback` 區塊和其他類型的區塊一樣略過（沒有開啟備援時 API 不會送出它）。

### 工具鏈：Kotlin 2.5.0、AGP 9.4.1、Gradle 9.8.1、JVM 17、Xcode 27

- Kotlin 2.5.0：BuyLedger 預計用 2.5；Xcode 27 只有 Kotlin 2.5.0 以上支援（2.4.20 只到 Xcode 26.4），本機與 `xcode-27` runner 都是 Xcode 27。
- 取用端需要 Kotlin 2.5.0 以上：klib 不保證向前相容，KMP 專案的 common 與 iOS 程式要用 2.5.0 以上的編譯器；只在 Android 或 JVM 模組使用時，Kotlin 2.4 有機會讀得了 2.5 的 metadata，但官方不保證，`kotlin/README.md` 只寫 2.5.0 以上。第一版提案寫「Kotlin 2.4 也能使用」，查證後改正。
- AGP 9.4.1：KGP 2.5.0 支援的最高 AGP 版本，與 BuyLedger、LeoKit 相同；它要求 Gradle 9.6.0 以上、JDK 17 以上、SDK Build Tools 36.0.0。
- Gradle 9.8.1：KGP 2.5.0 支援的最高版本，也高於 AGP 9.4.1 的下限 9.6.0；9.9.4 雖然較新，但超出 KGP 的支援範圍。
- JVM 17：JVM target 的位元組碼與 Gradle module metadata 的 `org.gradle.jvm.version` 都是 17，Android target 的 `jvmTarget` 也是 17，與 LeoKit 相同。本機只有 JDK 25，不用 toolchain（會要求安裝 JDK 17 或多一個自動下載的 plugin），JVM target 改以 `jvmTarget = 17` 加 `-Xjdk-release=17`，讓 JDK 25 編譯時只看得到 JDK 17 的 API；Android target 由 `compileSdk` 的 `android.jar` 決定看得到的 API，不加 `-Xjdk-release`。不用 toolchain 時 KGP 不會在 module metadata 宣告 JVM 版本（2026-12-22 實作 3.1 時以 `publishToMavenLocal` 的產出確認），所以 jvm target 另外以 `attributes.attribute(TargetJvmVersion.TARGET_JVM_VERSION_ATTRIBUTE, 17)` 宣告。
- Android SDK：建置需要 platform 37 與 Build Tools。本機以 git 忽略的 `kotlin/local.properties` 的 `sdk.dir` 指向 `~/Library/Android/sdk`，缺少的 platform 與 Build Tools 由 AGP 自動下載（授權已接受）；CI 用 runner 內建的 `ANDROID_HOME`。
- `explicitApi()`（strict）：公開宣告一律寫明可見度，避免不小心把內部型別公開；KGP 的 `explicitApi()` 只套用在 main 的 source set，測試不受影響。

### 依賴範圍

- 執行期，`commonMain` 的 `api`：`kotlinx-coroutines-core` 1.11.0（`Flow` 出現在公開 API）、`ktor-client-core` 3.6.3（`HttpClientEngine` 出現在公開 API）。
- 執行期，`commonMain` 的 `implementation`：`kotlinx-serialization-json` 1.13.0（只在內部使用）。
- 測試：`commonTest` 有 `kotlin("test")`、`kotlinx-coroutines-test`、`ktor-client-mock`；實際 API 測試的 engine 只在測試使用：`jvmTest` 與 `androidHostTest` 用 `ktor-client-okhttp`，`iosTest` 用 `ktor-client-darwin`。
- 建置：Kotlin Gradle plugin 2.5.0、Android Gradle plugin 9.4.1、`com.vanniktech.maven.publish` 0.37.0。
- 版本集中在 `kotlin/gradle/libs.versions.toml`。App 的 Ktor 版本較新時，Gradle 取較高的版本；Ktor 3 的 minor 版之間維持相容，這是 Ktor 的承諾，不是本 repo 的實測。
- Swift 版「library 不依賴外部套件」的決定（`add-swift-package-foundation` / 採用多 target 分層）只適用於 Swift Package，不受影響；Kotlin 沒有標準的串流 HTTP 與 coroutine 可用，這三個依賴是 JetBrains 官方的函式庫。

### 發佈：com.vanniktech.maven.publish 發佈到 Maven Central，owner 在本機發佈

- `lkaikit` 模組以 vanniktech plugin 的 `KotlinMultiplatform(JavadocJar.Empty(), SourcesJar.Sources())`（不傳 `androidVariantsToPublish`，Android-KMP plugin 不需要）設定座標、POM（名稱、說明、網址、MIT 授權、開發者、SCM）、sources jar、空的 javadoc jar（Central 要求要有）與全部簽章，目的地是 Central Portal。
- 發佈的內容是 KMP 的五個 publication：根 `lkaikit`（Gradle module metadata 指向各平台）、`lkaikit-android`（AAR）、`lkaikit-jvm`（jar）、`lkaikit-iosarm64` 與 `lkaikit-iossimulatorarm64`（klib）。取用端只寫 `io.github.leoho0722:lkaikit:<版號>`，Gradle 依 target 選平台的 artifact。
- iOS 的 klib 要在 macOS 上編譯，所以由 owner 的 Mac 發佈；憑證只在 owner 的電腦，repo 與 CI 都沒有：Central 的 user token（`mavenCentralUsername`、`mavenCentralPassword`）放在 `~/.gradle/gradle.properties`，簽章金鑰（`signingInMemoryKey`、`signingInMemoryKeyPassword`）在發佈的那一次以 `ORG_GRADLE_PROJECT_` 開頭的環境變數傳入，不寫進檔案。2026-12-22 實作 5.1 時查 vanniktech 的 Central 文件：`signingInMemoryKey` 是 `gpg --export-secret-keys --armor` 的整段多行輸出，放進 `gradle.properties` 要另外處理換行，以環境變數傳入不必處理，私鑰也不會以明文留在磁碟上。發佈步驟寫在 `kotlin/README.md`：在乾淨的 `main` 最新 commit 執行測試、`publishToMavenCentral` 上傳後在 Central Portal 確認再發佈（或 `publishAndReleaseToMavenCentral` 一次完成）、在同一個 commit 打 `kmp-<版號>` tag 並推送。
- 每次發佈、推送 tag 都要 owner 明確同意（BuyLedger 派工與本 repo 的規則）。
- 發佈前的不變條件以 Gradle task `checkReleaseState` 檢查，發佈到 Central 的 task（`prepareMavenCentralPublishing` 與所有 `PublishToMavenRepository` 型別的 task）依賴它與 `check`，每個測試 task 都 `mustRunAfter` 它：工作目錄有修改或沒有追蹤的檔案（`git status --untracked-files=all`，不受使用者的 `status.showUntrackedFiles` 影響）、`HEAD` 不是 origin 上 `main` 最新的 commit、`VERSION_NAME` 不是 `MAJOR.MINOR.PATCH`、生效的 `VERSION_NAME` 和 `gradle.properties` 的不同（`-PVERSION_NAME` 等設定會蓋過檔案的值，發佈 plugin 讀的是蓋過之後的值）、`kmp-<版號>` tag 已經存在（本機或 origin），或任何測試失敗時，在上傳之前失敗。上傳的 task 以 Gradle 的型別 `PublishToMavenRepository` 認（`publishToMavenLocal` 是另一個型別 `PublishToMavenLocal`，本模組唯一的遠端 repository 是 plugin 加的 `mavenCentral`），不靠 plugin 的 task 名稱，plugin 改了名稱也不會不出聲地漏掉檢查；簽章是否必須用同一個條件（第二輪審查 fable S2、opus S2–S4）。origin 的 `main` 與 tag 以 `git ls-remote` 直接查，不依賴本機有沒有先 fetch。`publishToMavenLocal` 不檢查。理由：Central 的版本不能覆蓋也不能刪除，原本這些條件只寫在 README 的步驟；Swift 版同類的條件由 `release.sh` 與它的測試守著（審查 fable S5）。在同一次執行跑 `check`，因為 CI 只在 PR 執行，`main` 的合併 commit 沒有跑過，發佈的機器（JDK 25）也和 CI（JDK 17）不同。2026-12-22 在 scratchpad 的暫時 repo（origin 是本機的 bare repo）實測範例表的每一列，加上 `status.showUntrackedFiles=no` 時的未追蹤檔案，結果都與 kotlin-library「Refuse to publish a state that cannot be released」的範例表相同；`publishToMavenCentral` 與 `publishAndReleaseToMavenCentral` 的 `--dry-run` 確認 `checkReleaseState` 排在每個測試 task 與所有上傳之前，`publishToMavenLocal` 不含它。升級發佈 plugin、KGP 或 Gradle 之後要重做這個 `--dry-run`，寫在 README 的「開發規範」。考慮過寫成 shell script：要遵守 bash 3.2 的限制並加進 `run-tests.sh`，也可能忘了執行；Gradle task 直接成為發佈 task 的依賴。
- owner 的一次性準備：Central Portal 帳號（以 GitHub 登入時 `io.github.leoho0722` 命名空間自動驗證）、產生 user token、建立 GPG 金鑰並把公鑰上傳到 keyserver（例如 `keys.openpgp.org`）。LeoKit 改發佈到 Maven Central 時共用同一個命名空間與金鑰。
- plugin 的信任：它在發佈時讀得到簽章金鑰與 Central 的 token。它是 Kotlin 生態系發佈到 Central 最常用的 plugin，版本固定在 version catalog，只在 owner 發佈的那次建置執行；CI 的測試不提供任何憑證。
- 0.37.0 測試過的組合（Gradle 9.7.0-milestone-1、AGP 9.4.0-alpha01、KGP 2.4.0）比本專案的 Gradle 9.8.1、AGP 9.4.1、KGP 2.5.0 舊，所以本機以 `publishToMavenLocal`（不簽章、不上傳）檢查產出的檔案，並以「以暫時的 Android App 與 KMP 專案驗證取用」實際取用一次；實作時確認沒有簽章金鑰時這個 task 可以執行。
- 2026-12-22 實作 3.1 時查 0.37.0 的原始碼：`signAllPublications()` 讓版號不是 `-SNAPSHOT` 的發佈一律必須簽章，沒有金鑰時 `publishToMavenLocal` 在 `signAndroidPublication` 失敗。`lkaikit/build.gradle.kts` 在 plugin 設定之後，以 Gradle signing plugin 的條件式簽章（`SigningExtension.setRequired`）改成「task graph 裡有發佈到 `mavenCentral` repository 的 task 時才必須簽章」：本機發佈在沒有金鑰時略過簽章、有金鑰時照常簽章；發佈到 Central 時沒有金鑰就失敗，不會上傳沒有簽章的檔案。以 `--dry-run` 加 init script 印出結果確認：`publishToMavenLocal` 為不必須，`publishToMavenCentral` 與 `publishAndReleaseToMavenCentral` 為必須。另外，`coordinates()` 不能傳版號：plugin 自己讀 `VERSION_NAME` 並鎖定，再傳會在設定階段失敗。
- 考慮過的替代方案：
  - 不用 plugin，以 `maven-publish` 加 `signing` 輸出到資料夾、打包後用 Central Portal 的 Publisher API 上傳：少一個第三方 plugin，但要自己維護 KMP 五個 publication 的 javadoc jar、打包與上傳的 script。否決。
  - 這個 change 就做 GitHub Actions 的發佈 workflow：要把簽章金鑰與 token 放進 repository secrets，再加 tag 的推送權限與它的測試；第一版只需要發佈一次。延後到另一個 change。

### Kotlin 版的版號與 tag 獨立

- 版號只有一個來源：`kotlin/gradle.properties` 的 `VERSION_NAME`，格式 `MAJOR.MINOR.PATCH`，從 `0.1.0` 開始，與 Swift 版的 `LKAIKitInfo.version` 無關。
- 發佈的 commit 打 `kmp-<版號>` tag（例如 `kmp-0.1.0`），同一個版號只發佈一次（Maven Central 不允許覆蓋）。第一版提案的前綴是 `android-`，改成 KMP 後是 `kotlin-`；使用者在 2026-12-22、第一次發佈之前決定改成 `kmp-`，沒有任何已經存在的 tag 要處理。
- Swift 版的 tag 維持 `MAJOR.MINOR.PATCH`，沒有前綴就是 Swift 版。使用者考慮過把 Swift 版改成 `ios-<版號>`、之後移除現有的 tag，2026-12-22 以 Swift 6.4.4 在暫時的 repo 實測後決定不改：
  - 只有 `ios-0.1.0` tag 時，`exact: "0.1.0"`、`from: "0.1.0"` 都失敗（`no versions of 'lib' match the requirement`）；`exact: "ios-0.1.0"` 連 manifest 都讀不過（`Invalid semantic version string`）。`revision: "ios-0.1.0"` 可以解析，但以版本號發佈的套件不能依賴它。
  - 移除 `0.1.0` tag 之後，以 `exact: "0.1.0"` 釘選的 App 還有 `Package.resolved` 時能解析，`swift package update` 就失敗；BuyLedger iOS 是這樣釘選的。
  - `x.y.z` 與 `ios-x.y.z` 並存時 SwiftPM 只看前者，所以 `ios-` 只能當標示；Swift 版也支援 macOS、Kotlin 版也有 iOS target，這個標示容易誤會，不加。
- `kmp-` 開頭的 tag 不符合 SwiftPM 的版本格式，SwiftPM 解析 Swift 版時不會看到它；`release.sh` 只把名稱符合版號格式的 tag 當成版本 tag，也不受影響。package-distribution「Release tag matches the package version」改成只約束 `MAJOR.MINOR.PATCH` 形式的 tag。
- 理由：兩版的 API 與發佈節奏不同，綁同一個版號會讓只改一邊時另一邊也要發一個沒有變更的版本。
- 0.x 期間的版號規則與 Swift 版相同：破壞公開 API 時升 MINOR，其他升 PATCH。提高取用端的最低需求也算破壞、升 MINOR：Kotlin 版本（klib 不向前相容，取用端要跟著升）、Ktor 的 major 版（`HttpClientEngine` 在公開的建構子上）、JVM 版本、`minSdk`，或移除 target（審查 fable S1）。

### Swift 版只在產品的檔案變更時發版

**Supersedes**: skip-release-for-root-docs / 不排除其他文件或設定：`docs/adding-a-provider.md`、`docs/releasing.md`、`.github/`、`LICENSE`、`.gitignore` 等照常發版。使用者這次只要求這三個檔案；要再加時依 `docs/releasing.md` 5.2 修改。

- 會發 Swift 版的檔案只有 `Sources/` 底下的檔案，與根目錄的 `Package.swift`、`Package.resolved`、`action.yml`：Swift Package、`lkai` 與 setup action 都由它們組成，和 `make-prompt.sh` 的 `<diff>` 範圍相同。其他檔案（`kotlin/`、`.github/`、`docs/`、`Tests/`、根目錄的說明文件）都是不發版的檔案。
- 理由：使用者在 2026-12-22 要求 Kotlin 版的任何工作都不影響 Swift 版號。排除清單做不到：Kotlin 版的 workflow、發版 script 與手冊在 `.github/` 與 `docs/`，改了就會發一個 Swift 版沒有變更的 PATCH，連合併這個 change 也會。`skip-release-for-root-docs` 的 design 也寫明要加第三批路徑時，再評估改成正向清單；`kotlin/` 就是第三批。
- 作法：`release.yml` 的 `paths-ignore` 換成 `paths`，`release.sh` 的 `release_neutral_patterns` 換成 `release_relevant_patterns`，兩份清單的 pattern 相同；`release.sh` 以 `:(glob)<pattern>` 交給 `git diff`，結果是空的就沒有可發佈的變更。GitHub 文件（workflow syntax 的 paths 一節，2026-12-22 查證）：「If at least one path matches a pattern in the `paths` filter, the workflow runs.」；push 以前後兩個 commit 的 two-dot diff 判斷；超過 1,000 個 commit 或產生 diff 逾時時一律執行，這時由 `release.sh` 擋下。
- spec 保留 requirement 的名稱「Release-neutral files」與「不發版的檔案」這個詞，只改定義：其他 requirement 與手冊都引用它，不必跟著改。
- 測試：範例表的每一列各一個測試；兩份清單不同步時，漏在 `release.yml` 的會不觸發、漏在 `release.sh` 的會開了 runner 卻不發版，所以測試直接比對兩份清單，取代原本「`paths-ignore` 的每一條都讓 `release.sh` 不發版」的測試。
- 取捨：改發版 script 或 workflow 之後不會立刻有一次發版驗證它，要等下一次 Swift 的變更；需要時以 `workflow_dispatch` 的 dry run 試跑。之後新增產品的檔案（例如 `Sources/` 以外的 plugin 資料夾）要加進兩份清單，忘了加時不會自動發版。
- 考慮過的替代方案：在排除清單加 `.github/**`、`docs/**` 等：每多一類檔案就要再加一條，漏加的結果是多發一版；正向清單只跟產品的組成有關。否決。

### kotlin/ 不觸發 Swift 發版

- 觸發與發版判斷的部分（下面三點）已由「Swift 版只在產品的檔案變更時發版」取代，保留作為紀錄；給 AI 的 prompt 排除 Kotlin 版的部分（最後一點）仍然有效。
- release-automation「Release-neutral files」加入 `kotlin/` 底下的所有檔案；`release.yml` 的 `paths-ignore` 與 `release.sh` 的 `release_neutral_patterns` 各加一條 `kotlin/**`（依 `docs/releasing.md` 5.2 的寫法與同步規則），`docs/releasing.md` 3.1 的清單同步。
- `test-release.sh` 已經逐條讀 `paths-ignore` 並確認 `release.sh` 判斷為不發版，新的一條自動被涵蓋；spec 的兩張範例表加上 `kotlin/` 的列，並補對應的 bash 測試。
- `.github/workflows/kotlin.yml` 在 `.github/` 底下，不是不發版的檔案；這是現行規則（改 `.github/` 會升版），這個 change 不改。
- 其他檔案觸發的 Swift 發版，給 AI 的 prompt 也不算 Kotlin 版：`make-prompt.sh` 的 `<commits>` 與 `<stat>` 以 pathspec 排除 `kotlin/`（`git log` 加 `--full-history`，免得路徑篩選略過 merge 另一邊的 commit），兩份範本加一段說明 Kotlin 版不屬於這次發版的公開介面，commit 標題中描述 Kotlin 版的部分不影響升級等級、不寫進 Release Notes。release-automation「Change data in prompts」跟著修改。理由：原本只在觸發與發版判斷排除 `kotlin/`，只改 `kotlin/` 的 commit 不發版，但它們的標題與變更統計會累積到下一次 Swift 發版，AI 可能因為 `feat(kotlin): ...` 升成 minor，Release Notes 也會寫進 Kotlin 的功能（審查 opus W2、fable W1）。同時改 `kotlin/` 與其他檔案的 commit（例如這個 change 自己的 commit）的標題仍會出現，所以範本也要說明。考慮過把整份不發版清單都排除：`docs/spectra/` 與 README 的變更仍是 Swift 版的資料（通常是 patch），只有 `kotlin/` 屬於另一個產品。否決。

### 獨立的 Kotlin CI workflow，在 xcode-27 runner 執行

- 新增 `.github/workflows/kotlin.yml`，不改 `ci.yml`：continuous-integration 既有的 requirement 都在描述 `ci.yml` 的單一 job，另開一個 workflow 只需要 ADDED 一個 requirement。
- 觸發與 `ci.yml` 相同（每個 PR 的 opened、synchronize、reopened，不依路徑篩選），權限只有 `contents: read`，同一個 PR 的新 run 取消舊的。
- 在 `xcode-27` runner 執行：iOS 模擬器的測試只能在 macOS 跑，這個 runner 也已經有 JDK 17、Android SDK（platform 37、Build Tools 36.0.0）與 iOS 27 的模擬器。第一版提案用 `ubuntu-latest`，改成 KMP 後換成這個 runner。
- 以 `actions/setup-java` 安裝 JDK 17（Temurin）、`gradle/actions/setup-gradle` 驗證 Gradle wrapper，再於 `kotlin/` 執行 `./gradlew check :lkaikit:compileKotlinIosArm64`：`check` 跑 JVM、Android host 與 iOS 模擬器的測試，但不編譯只能在實機執行、沒有測試 task 的 `iosArm64`（2026-12-22 審查 opus S3 後以 `--dry-run` 確認），所以另外編譯。第三方 action 以完整的 commit SHA 固定，`actions/checkout` 用和 `ci.yml` 相同的 SHA。
- 不快取 Gradle 的資料夾（`cache-disabled: true`）。2026-12-22 實作 4.1 時查 setup-gradle v6.5.0 的文件：它只在預設分支寫入快取，`pull_request` 的快取範圍是 `refs/pull/<編號>/merge`，只有同一個 PR 之後的 run 讀得到；這個 workflow 只在 PR 執行，照預設快取永遠不會被寫入。第一版的 design 寫「驗證 Gradle wrapper 並快取 Gradle 的資料夾」，這個前提不成立，所以明確關掉，每次 run 都從空的 Gradle 資料夾開始。
- 逾時 30 分鐘：Kotlin/Native 的工具鏈與所有依賴在每次 run 下載。第一個 PR（#19）的 run 實測整個 job 6 分 26 秒，「執行 Kotlin 的測試」這一步 5 分 48 秒，不必加快。超過 20 分鐘時再決定怎麼加快：同樣受上面的快取範圍限制，只在 PR 執行時寫入的快取（包括另外快取 `~/.konan`）只有同一個 PR 之後的 run 用得到，要讓每個 PR 都用到，得另外在 `main` 執行一次寫入快取的 job。
- 不提供任何金鑰，實際 API 測試不會呼叫 API。

### 測試：kotlin.test 與 MockEngine 在每個 target 執行，實際 API 測試以環境變數開啟

- 測試寫在 `commonTest`，`./gradlew check` 在 JVM、Android host（`withHostTest {}` 開啟）與 iOS 模擬器（`iosSimulatorArm64`）各執行一次；`iosArm64` 只編譯。單元測試以 `MockEngine` 回傳 SSE 位元組，走完真正的 Ktor 請求、切行、解析與事件對應；取消的測試讓 `MockEngine` 回傳一個不關閉的 `ByteChannel`，取消收集端後確認通道被取消、收集端得到的是 `CancellationException`。
- `UnresolvedAddressException` 的分類只在 JVM 與 Android，測試分別寫在 `jvmTest` 與 `androidHostTest`。
- JVM 與 Android host 的測試用 JUnit 4（KGP 與 AGP 的預設，不另外設定 `useJUnitPlatform()`），Kotlin/Native 用內建的實作。
- JVM 與 Android host 的測試關閉 kotlinx.coroutines 的 stack trace recovery（`lkaikit/build.gradle.kts` 對所有 `Test` task 設定 `kotlinx.coroutines.stacktrace.recovery=false`）：Gradle 的測試預設開啟 assertion，kotlinx.coroutines 因此進入 debug 模式，例外跨過 coroutine 時換成複本，`cause` 是原本的例外。2026-12-22 實測沒有這項設定時，檢查「同一個例外」的四個測試在 JVM 失敗，加上後全部通過。Android（ART 不開啟 assertion）、iOS 與沒有 `-ea` 的 JVM 應用不會換，測試照它們的行為執行；`kotlin/README.md` 註明以 `-ea` 執行的 JVM 應用會收到複本。
- 測試函式以中文命名（「受測對象_情境_預期結果」），上方加 `// spectra-scenario: <capability> / <情境>`，和 Swift 版的規則相同。名稱只用中文字、英數字與底線，這些都是 Kotlin 的合法識別字，不需要 backtick，也不含 Android 與部分平台不接受的空白；實作時先以一個中文名稱的測試在三個 target 確認可以編譯與執行，不行時改用英文名稱並在註解寫中文。
- 實際 API 測試（`LKAnthropicClientLiveTest`）寫在 `commonTest`，engine 與金鑰由各平台的 test source set 提供：`jvmTest` 與 `androidHostTest` 用 OkHttp engine、讀 `LKAI_ANTHROPIC_API_KEY`；`iosTest` 用 Darwin engine，模擬器內的測試程序讀到的 `LKAI_ANTHROPIC_API_KEY` 要由呼叫端以 `SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY` 傳入。測試呼叫 `claude-haiku-5-5`，會產生費用（三個 target 各一次）。
- 沒有金鑰時：JVM 與 Android host 以 JUnit 4 的 `Assume` 顯示為略過；kotlin.test 沒有共通的略過 API，Kotlin/Native 的測試只能直接結束、算成通過，不呼叫 API。有金鑰時測試印出一行「live test ran」與收到的文字長度，用來確認 iOS 那次確實呼叫過。
- iOS 的實際 API 測試在開機的模擬器執行。2026-12-22 實作 6.1 時發現：KGP 2.5.0 的 `KotlinNativeSimulatorTest` 預設 `standalone = true`，以 `xcrun simctl spawn --standalone` 在沒有開機的模擬器執行測試，這種程序無法驗證任何 TLS 憑證（以暫時的診斷測試對 apple.com、google.com、api.anthropic.com、api.openai.com、github.com 各發一個 GET，Darwin engine 都回報 `NSURLErrorDomain` -1202 或 -1200，本機的 `openssl s_client` 看到的憑證鏈正常；開機一台模擬器並設 `standalone = false` 後五個都連得上）。只用 `MockEngine` 的測試不受影響，實際 API 測試卻以 `Transport` 失敗。`lkaikit/build.gradle.kts` 加上選用的 Gradle property `lkaikit.iosSimulatorDevice`（已開機的模擬器的 UDID，或 `booted`）：指定時改為 `standalone = false` 並在那台模擬器執行，沒有指定時照 KGP 的預設，`./gradlew check` 與 CI 不需要先開機。考慮過一律改成 `standalone = false`：KGP 不會自己開機，每次 `check` 與 CI 都要先開機一台模擬器，否決。
- 有金鑰時所有測試 task 不追蹤狀態：金鑰不是測試 task 的輸入（也不該是，值會進到 Gradle 的狀態檔與 build cache 的 key），所以 `LKAI_ANTHROPIC_API_KEY` 或 `SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY` 有值時，`lkaikit/build.gradle.kts` 對所有 `AbstractTestTask` 呼叫 `doNotTrackState`，每次都執行、結果也不存進 build cache。2026-12-22 實作 5.1 時原本改成在每個測試 task 後面各加 `--rerun`（`--rerun` 只作用在它前面的那一個 task，寫在 `check` 後面時三個測試 task 都是 `UP-TO-DATE`）；審查（fable S7）指出靠文件提醒容易漏，改成 build script 處理。實測（以 `--tests` 篩掉實際 API 測試、金鑰給假值）：沒有金鑰時第二次是 `UP-TO-DATE`，清掉輸出後是 `FROM-CACHE`（`gradle.properties` 開啟了 build cache，風險比審查說的大）；設了金鑰時兩種情況都執行，只設 `SIMCTL_CHILD_` 的那一個也一樣。考慮過把「有沒有金鑰」宣告成 task 的輸入：只在有無改變時重跑，有金鑰時連跑兩次仍是 `UP-TO-DATE`。否決。
- 執行：`cd kotlin && ./gradlew check`；開發時只跑 JVM：`./gradlew :lkaikit:jvmTest --tests '<完整類別名稱>'`。測試名稱有中文，執行時維持 UTF-8 locale（Gradle 的 `org.gradle.jvmargs` 加 `-Dfile.encoding=UTF-8`）。

### 以暫時的 Android App 與 KMP 專案驗證取用

- 實作完成後，在 scratchpad 建一個暫時的 Gradle 專案（AGP 9.4.1、Kotlin 2.5.0），從 `publishToMavenLocal` 的產物取用 `io.github.leoho0722:lkaikit:0.1.0`，有兩個模組：
  - `shared`：KMP 模組，套用 Android-KMP plugin，target 是 Android（minSdk 31）、`iosArm64`、`iosSimulatorArm64`；`commonMain` 依賴 `lkaikit`，有一個接受 `HttpClientEngine` 並呼叫 `LKAnthropicClient(...).stream(...)` 的函式，`iosMain` 依賴 `ktor-client-darwin` 並以 `Darwin.create()` 呼叫它；`iosSimulatorArm64` 宣告一個 debug framework。
  - `app`：Android App 模組，`compileSdk` 37、`minSdk` 31、release 開啟 R8，依賴 `shared`、`lkaikit` 與 `ktor-client-okhttp`，以 `OkHttp.create()` 建立 client 並呼叫 `stream`（只要編譯，不連網）。
- 執行 `:app:assembleRelease`、`:shared:compileKotlinIosArm64` 與 `:shared:linkDebugFrameworkIosSimulatorArm64`，全部成功。專案不進 repo，結果與指令記在 tasks。
- 理由：這是唯一能實際證明「minSdk 31 的 Android App 可以使用、R8 縮減不出錯」與「KMP 專案的 common 與 iOS 程式可以依賴、klib 可以連結」的檢查，也同時驗證 vanniktech plugin 在本專案組合下產出的 Gradle module metadata 能讓 Gradle 選到正確的平台 artifact。

## Implementation Contract

**公開 API（`io.github.leoho0722.lkaikit`，全部在 `commonMain`）**

- `interface LKAIChatClient`：`fun stream(request: LKAIChatRequest): Flow<LKAIChatStreamEvent>`；`suspend fun invoke(request: LKAIChatRequest): LKAIChatResponse`（預設實作）。
- `class LKAIChatRequest(model: String, messages: List<LKAIMessage>, systemPrompt: String? = null, maxOutputTokens: Int, effort: LKAIEffort? = null)`，建立時不檢查。
- `class LKAIMessage(role: LKAIMessageRole, text: String)`；`enum class LKAIMessageRole { USER, ASSISTANT }`。
- `enum class LKAIEffort { NO_REASONING, MINIMAL, LOW, MEDIUM, HIGH, XHIGH, MAX }`。
- `abstract class LKAIChatStreamEvent`（internal 建構子）：`class TextDelta(text: String)`、`class Finished(completion: LKAIChatCompletion)`。
- `class LKAIChatCompletion(finishReason: LKAIFinishReason, usage: LKAIUsage?, respondingModel: String?)`；`enum class LKAIFinishReason { COMPLETED, MAX_OUTPUT_TOKENS, CONTEXT_WINDOW_EXCEEDED }`。
- `class LKAIUsage(inputTokens: Int, outputTokens: Int, cachedInputTokens: Int?, reasoningOutputTokens: Int?)`。
- `class LKAIChatResponse(text: String, completion: LKAIChatCompletion)`。
- `abstract class LKAIException : Exception`（internal 建構子），`abstract val isRetryable: Boolean`，子類別見「錯誤以 LKAIException 單一型別、巢狀子類別表示種類」的表。

**公開 API（`io.github.leoho0722.lkaikit.anthropic`）**

- `class LKAnthropicClient(apiKey: String, engine: HttpClientEngine) : LKAIChatClient`，`toString()` 是 `LKAnthropicClient()`。

**行為**

- 收集 `stream` 時：先檢查請求（不合法時丟 `InvalidRequest`，不送網路請求）→ `POST https://api.anthropic.com/v1/messages`（標頭 `x-api-key`、`anthropic-version: 2026-10-21`、`content-type: application/json`；內容含 `model`、`max_tokens`、`messages`、`stream: true`，有值時才有 `system` 與 `output_config.effort`）→ 非 2xx 時讀錯誤內容並丟出分類後的 `LKAIException` → 2xx 時依序交出 `TextDelta`，在 `message_stop` 交出 `Finished` 後結束。
- 例外：收集端取消時的 `CancellationException` 原樣傳遞；收集端沒有取消時 engine 丟出的 `CancellationException`、`kotlinx.io.IOException`（以及 JVM 與 Android 上的 `UnresolvedAddressException`）包成 `Transport`；`LKAIException` 原樣；其他 `Exception` 包成 `InvalidResponse`；`Error` 原樣傳遞；收集端在 `emit` 丟出的例外原樣傳遞。金鑰含有可見 ASCII 以外的字元時，在 engine 收到請求之前丟出沒有 `cause` 的 `InvalidApiKey`。
- 每個 target 的行為相同；函式庫本身不寫任何 log。

**驗收**

- `cd kotlin && ./gradlew check` 0 失敗；JVM、Android host 與 iOS 模擬器三個測試 task 的執行數都大於 0；沒有金鑰時 JVM 與 Android host 的實際 API 測試顯示為略過。
- 有金鑰時三個 target 的 `LKAnthropicClientLiveTest` 都通過，輸出都有「live test ran」（主對話以 Keychain 的金鑰執行）。
- `./gradlew :lkaikit:publishToMavenLocal` 產出五個 publication，每個都有 POM 與 Gradle module metadata，四個平台的 publication 另有 sources jar、javadoc jar 與產物（AAR、jar、兩個 klib）；POM 的依賴只有「依賴範圍」列出的三個執行期依賴（與 Kotlin 標準函式庫，含它們的平台 artifact），沒有任何 Ktor engine。
- 暫時專案的 `:app:assembleRelease`、`:shared:compileKotlinIosArm64` 與 `:shared:linkDebugFrameworkIosSimulatorArm64` 成功（見最後一個決定）。
- `bash .github/scripts/release/tests/run-tests.sh` 0 失敗；`actionlint` 對 `kotlin.yml`、`release.yml` 沒有錯誤；`shellcheck -x -s bash` 對 `release.sh` 與 `test-release.sh` 沒有錯誤。
- `swift test` 的結果不變（Swift 的程式沒有修改）。

**範圍**

- 在範圍內：`kotlin/` 的 Gradle 專案與 `lkaikit` 模組、`.github/workflows/kotlin.yml`、Swift 版發版條件改成正向清單、文件。
- 不在範圍內：Swift 的程式與 `Package.swift`、`ci.yml`、其他供應商、拒答備援、Swift 能匯入的 framework、其他 target、CI 自動發佈、實際發佈到 Maven Central 與推送 tag（各自取得 owner 同意後執行）。

## Risks / Trade-offs

- [兩份實作之後各改各的，行為漸漸不同] → Kotlin 的結構照 Swift 切分、測試資料照抄 Swift 版。`AGENTS.md` 的「改之前先讀」、`docs/adding-a-provider.md` 第 1 章與 `docs/spectra/config.yaml` 的 context 寫明雙向的義務：Swift 的 chat-client、anthropic-provider spec，或 `Sources/LKAICore`、`Sources/LKAIAnthropic` 的行為改了（不改 spec 的修正也算），檢查 Kotlin 版；Kotlin 版的行為改了或查到 Anthropic API 的新事實，檢查 Swift 版與手冊第 4 章。`kotlin/README.md` 記下移植基準（Swift 版 `0.3.1`），手冊第 3 章 effort 的反向義務也列入 Kotlin 版的兩處（審查 fable W3）。README「每次發佈」的第 1 步以 `git log <移植基準>..origin/main` 列出 Swift 版之後的變更對帳，再更新移植基準，讓對帳成為每次發佈都做的步驟（第二輪審查 fable S3）。
- [各平台對同一段位元組的行為不同，例如無效 UTF-8 的替換字元數] → 測試在三個 target 都執行；某個 target 不同時，以 Swift 版的結果為準修正實作，不放寬測試。
- [vanniktech 0.37.0 沒有測試過 Gradle 9.8.1、AGP 9.4.1、KGP 2.5.0 的組合] → 以 `publishToMavenLocal` 檢查產出、以暫時專案實際取用；不相容時先找 plugin 的新版，沒有時改用替代方案並更新這份 design。
- [Kotlin 2.5.0 列出的 Xcode 是 27.0，本機是 27.3] → 同一個主版本；Kotlin 只顯示相容性警告時照常進行並記在 tasks，編譯失敗時改用 runner 也有的較舊 Xcode 27 並記錄原因。
- [本機的 Android SDK 沒有 platform 37，要靠 AGP 自動下載] → 下載失敗時記錄原因，改請 owner 以 Android Studio 的 SDK Manager 安裝 platform 37 與 Build Tools 36.0.0。
- [CI 的 macOS runner 比 ubuntu 慢，Kotlin/Native 的工具鏈每次下載] → 第一個 PR 記下實際時間，超過 20 分鐘時依「獨立的 Kotlin CI workflow，在 xcode-27 runner 執行」決定怎麼加快；記在 `kotlin/README.md`「延後處理的事項」。
- [BuyLedger 的 Ktor 或 coroutines 版本與本函式庫不同] → Gradle 取較高的版本；Ktor 3 的 minor 版之間承諾相容。BuyLedger 整合時以它自己的建置確認。
- [取用端的 Kotlin 低於 2.5.0] → klib 不保證向前相容；`kotlin/README.md` 與回覆 BuyLedger 時寫明需要 Kotlin 2.5.0 以上。
- [BuyLedger 的共用模組若有 `iosX64` 等其他 target，依賴會解析失敗] → 回覆 BuyLedger 時列出提供的 target；有需要時另開 change 新增 target。
- [本機發佈時從錯的 commit、有未提交修改的工作目錄，或以命令列蓋過的版號發佈] → 發佈到 Central 的 task 依賴 `checkReleaseState` 與 `check`，不符合時在上傳之前失敗；發佈後在同一個 commit 打 tag。Maven Central 的版本不能覆蓋，發錯時只能發新的 PATCH。發佈 plugin 改了上傳的方式（不再用 `PublishToMavenRepository`）時檢查會漏掉 → 升級後依 README 重做 `--dry-run`。
- [底層 engine 的例外文字可能含端點網址] → `Transport` 的 `cause` 是 engine 原本的例外（例如 Ktor 的逾時例外寫出網址）；端點固定、不含金鑰與查詢參數。`LKAIException` 自己的訊息不含網址，`kotlin/README.md` 提醒 App 不要把 `cause` 的文字寫進 log。
- [每次收集建立 HttpClient 的成本沒有量測] → 估計可以忽略；量測方式寫在決定裡，App 有大量短請求的需求時再量。
- [OkHttp engine 預設的讀取逾時是 10 秒，比 iOS 的 60 秒短] → `kotlin/README.md` 寫明並建議設 60 秒；函式庫不自己設定（見「HTTP 層注入 Ktor 的 HttpClientEngine」）。
- [沒有在 Android 實機或模擬器上執行過] → Android host test 是 JVM 上的 OkHttp，ART 上的差異（例如 TLS 的實作）沒有驗證；請 BuyLedger 在發佈前以 `publishToMavenLocal` 的產物試用、第一次整合時在實機確認，記在 `kotlin/README.md`「延後處理的事項」（審查 fable S6）。
- [合併這個 change 不應該發出 Swift 版] → 改動的檔案都不在「Swift 版只在產品的檔案變更時發版」的清單，push 用的是合併後的 `release.yml`，不會執行發版的 workflow；7.1 確認 `gh run list --workflow release.yml` 沒有新的 run、`LKAIKitInfo.version` 仍是 `0.3.1`。這些 commit 會出現在下一次 Swift 發版的 `<commits>`（同時改 `kotlin/` 以外檔案的才會），prompt 的範本要求 AI 不把描述 Kotlin 版的部分算進升級等級。
- [第一次發佈前 owner 的 Central Portal 準備沒有完成] → 程式與文件可以先合併，BuyLedger 在發佈完成、收到座標之後才開始整合。

## Migration Plan

1. 合併前：`./gradlew check`、三個 target 的實際 API 測試、`publishToMavenLocal`、暫時專案的建置、bash 測試與 lint 都通過；審查完成。
2. owner 同意後 commit、推送並開 PR，合併到 `main`（不會觸發 Swift 的發版）。
3. owner 同意後以 Orca mail 請 BuyLedger 在發佈前確認：共用模組的 target（有沒有 `iosX64`）與 Kotlin 版本（要 2.5.0 以上），可以先以 `publishToMavenLocal` 的產物試用。Maven Central 的版本不能刪除，target 或版本的需求不合時，先改再發佈（審查 fable S6）。結果（2026-12-22）：使用者直接確認不需要 `iosX64`、可以用 Kotlin 2.5.0，所以沒有寄這封信。
4. 之後的步驟由 `automate-kotlin-release` 處理：owner 的 Central Portal 與 GPG 準備、發佈 `0.1.0` 並打 `kmp-0.1.0` tag、以 Orca mail 回覆 BuyLedger 的對話（座標與版號、公開 API 摘要、提供的 target、minSdk 與 Kotlin 版本）。
- 回退：發佈前可以直接 revert 合併的 commit；發佈後 Maven Central 的版本不能刪除，有問題時修正並發佈新的 PATCH。

## Open Questions

- owner 的 Central Portal 帳號、`io.github.leoho0722` 命名空間與 GPG 金鑰是否已經為 LeoKit 準備好，目前不知道；在發佈那一步確認，沒有時由 owner 依 `kotlin/README.md` 的步驟準備。這不影響程式與文件的實作。
- （已確認，2026-12-22）BuyLedger 共用模組的 target 與 Kotlin 版本：使用者確認不需要 `iosX64`，可以用 Kotlin 2.5.0，目前提供的 target 不必增加（tasks 7.2）。
