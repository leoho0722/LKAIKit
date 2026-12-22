## Why

BuyLedger 3.0.0 改為 Kotlin Multiplatform，Android 版（之後以 3.0.0 上架）要提供 AI 訂單摘要，但 LKAIKit 目前只有 Swift Package，Android 模組（minSdk 31）與 KMP 的共用模組都用不到。BuyLedger 要在開始做 Android 畫面之前拿到一個以固定版本號從 Maven Central 取用、行為與 Swift 版一致的 Anthropic 串流 client（派工來源：BuyLedger「遷移到 KMP」對話，2026-12-22；使用者同日決定做成 KMP 函式庫）。

## What Changes

- 新增 Kotlin 版 LKAIKit：repo 根目錄的 `kotlin/` 是一個 Gradle 專案，只有一個 Kotlin Multiplatform library 模組 `lkaikit`，target 是 Android（minSdk 31、compileSdk 37）、JVM、iOS（`iosArm64`、`iosSimulatorArm64`）。程式都寫在 common，平台各自的部分只有「哪些例外算連線失敗」。
- 公開 API 與 Swift 版對應：`LKAIChatClient`（`stream` 回傳 `Flow`、`invoke` 彙整成完整回答）、`LKAIChatRequest`、`LKAIMessage`、`LKAIChatStreamEvent`（`TextDelta` 與 `Finished`）、`LKAIChatCompletion`、`LKAIFinishReason`、`LKAIUsage`、`LKAIEffort`，以及統一的錯誤型別 `LKAIException`，種類對應 Swift 的 `LKAIError`（取消除外：照 Kotlin 慣例傳遞 `CancellationException`）。
- 只提供 Anthropic：`LKAnthropicClient(apiKey, engine)`。端點、`anthropic-version`、`x-api-key` 標頭、一律以串流送出、事件與錯誤的對應都與 Swift 版相同；HTTP 層由呼叫端注入 Ktor 的 `HttpClientEngine`（Android 與 JVM 例如 OkHttp engine，iOS 例如 Darwin engine，測試用 `MockEngine`），沒有全域單例。
- 取消收集串流的 coroutine 時中斷 HTTP 請求，`CancellationException` 原樣往外傳，不轉成 `LKAIException`。
- 函式庫不儲存、不記錄金鑰；`LKAIException` 的訊息與各型別的文字表示不含金鑰、完整請求網址與對話內容。
- 發佈到 Maven Central，取用端寫 `io.github.leoho0722:lkaikit:<版號>`，Gradle 依 target 選 `lkaikit-android`、`lkaikit-jvm`、`lkaikit-iosarm64` 或 `lkaikit-iossimulatorarm64`；取用端只要 `mavenCentral()`、不需要憑證。Kotlin 版的版號獨立於 Swift 版，從 `0.1.0` 開始，發佈的 commit 打 `kmp-<版號>` tag；Swift 版的 tag 維持 `MAJOR.MINOR.PATCH`。
- iOS target 給 KMP 專案的 Kotlin 程式使用，不輸出 Swift 能直接匯入的 framework；Swift App（包括 BuyLedger iOS）繼續用 Swift 版。
- 新增 PR 時執行的 Kotlin 測試 workflow（在 `xcode-27` runner 跑 JVM、Android host 與 iOS 模擬器的測試）。
- Swift 版改成只在產品的檔案（`Sources/`、`Package.swift`、`Package.resolved`、`action.yml`）變更時發版：Kotlin 版的程式、workflow、發版 script 與手冊都不影響 Swift 版號。這取代 `skip-release-for-root-docs`「其他文件與 `.github/` 照常發版」的決定（使用者 2026-12-22 同意）。
- 文件：`kotlin/README.md`（取用方式、API 摘要、開發與發佈步驟）、根目錄 `README.md`、`AGENTS.md`、`docs/adding-a-provider.md`、`docs/releasing.md` 的發版條件。

## Capabilities

### New Capabilities

- `kotlin-library`：Kotlin 版的建置與發佈：Gradle 專案的位置與模組、target、Maven 座標與版號、Kotlin、JVM 與 Android 的版本、取用端的相容性、依賴範圍、不連網的測試、發佈到 Maven Central 與 tag 規則。
- `kotlin-chat-client`：Kotlin 版與供應商無關的對話介面：請求內容與檢查、`Flow` 串流與彙整呼叫、取消、`LKAIException` 的種類與可否重試、預設的 HTTP 狀態碼分類、連線失敗、無法解讀的回應、文字表示不含機密與對話內容。
- `kotlin-anthropic-provider`：Kotlin 版的 Anthropic client：建立方式與 HTTP 注入、Messages API 請求、串流文字、結束原因、用量、錯誤對應與金鑰保密。

### Modified Capabilities

- `release-automation`：「Release-neutral files」改成只有 `Sources/`、`Package.swift`、`Package.resolved`、`action.yml` 會發版，其他檔案都不發版，`release.yml` 與 `release.sh` 寫同一份清單；「Change data in prompts」讓給 AI 的 commit 標題與變更統計不含 Kotlin 版，兩份 prompt 說明 Kotlin 版不屬於這次發版（審查時加入）。
- `package-distribution`：「Release tag matches the package version」改成只約束 Swift 版的 tag（`MAJOR.MINOR.PATCH` 形式），Kotlin 版的 `kmp-<版號>` tag 由 `kotlin-library` 規定。
- `continuous-integration`：新增 Kotlin 測試 workflow 的 requirement；既有的 `ci.yml` 不變。

## Impact

- 新增：`kotlin/`（Gradle wrapper、`settings.gradle.kts`、`build.gradle.kts`、`gradle.properties`、`gradle/libs.versions.toml`、`lkaikit/` 模組的原始碼與測試、`README.md`、`CHANGELOG.md`）、`.github/workflows/kotlin.yml`。
- 修改：`.github/workflows/release.yml`（`paths-ignore` 換成 `paths`）、`.github/scripts/release/release.sh`（`release_relevant_patterns`）、`.github/scripts/release/tests/test-release.sh`、`.github/scripts/release/make-prompt.sh`（給 AI 的變更資料排除 `kotlin/`）、`.github/scripts/release/prompts/bump-level.md` 與 `release-notes.md`（說明 Kotlin 版不屬於這次發版）、`.github/scripts/release/tests/test-make-prompt.sh`、`docs/releasing.md`（3.1 的清單、5.2）、`docs/spectra/config.yaml`（context 加入 Kotlin 版的規則）、`.gitignore`（Gradle 與 Kotlin 的建置輸出、`kotlin/local.properties`）、根目錄 `README.md`、`AGENTS.md`、`docs/adding-a-provider.md`（Swift 版的 Anthropic 或對話介面改變時，檢查 Kotlin 版）。
- Swift 的程式、`Package.swift` 與既有的公開 API 不變；BuyLedger iOS 繼續用 Swift 版。
- 新的外部依賴只在 Kotlin 版：`kotlinx-coroutines-core`、`kotlinx-serialization-json`、`ktor-client-core`（執行期），建置時的 Kotlin Gradle plugin、Android Gradle plugin 與發佈用的 `com.vanniktech.maven.publish`。
- 建置 Kotlin 版需要 macOS（iOS target 要 Xcode 27）、JDK 17 以上與 Android SDK（platform 37）；取用端需要 Kotlin 2.5.0 以上。
- 合併時改動的檔案都不是會發 Swift 版的檔案，不會觸發 Swift 的發版。
- 發佈不在這個 change 進行，`0.1.0` 由另一個 change `automate-kotlin-release` 發佈。發佈需要 owner 一次性準備：Central Portal 帳號與 `io.github.leoho0722` 命名空間驗證、user token、GPG 簽章金鑰（公鑰上傳到 keyserver）；憑證不進 repo。發佈 iOS 的 klib 要在 macOS 上執行。
