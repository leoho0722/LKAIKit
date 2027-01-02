# Kotlin 版

`kotlin-consumer/` 是最小的 JVM 使用者程式，以 Maven 座標引用 `io.github.leoho0722:lkaikit`，使用 OkHttp engine。

- **來源**：先把目前工作區的函式庫發佈到 `.build/verify/maven/`，不是 `~/.m2`，也不會簽章或上傳。使用者程式只從那裡取得 lkaikit，取不到時失敗，不會改用 Maven Central 上已經發佈的版本。
- **怎麼連到替身**：在 OkHttp engine 加一個 interceptor，這是 App 也能用的公開做法。
- **檢查什麼**：和 Swift 版相同的情境與預期結果，見 [swift.md](swift.md)。取消照 Kotlin 慣例丟出 `CancellationException`，使用者程式把它記成 `cancelled`。兩版刻意不同的地方見 `kotlin/README.md`。
- **Gradle**：沿用 `~/.gradle` 的下載快取，但不讀裡面的 `gradle.properties`（可能有金鑰），也不留下 daemon。
- **需要**：JDK 17 以上與 Android SDK（`ANDROID_HOME`，沒有設定時用 `~/Library/Android/sdk`）；設定專案時 AGP 需要 SDK，但不編譯 Android 與 iOS。

沒有涵蓋 Android 與 iOS 的 target：共同流程都在 `commonMain`，平台不同的只有「哪些例外算連線失敗」，由 `./gradlew check` 的各平台測試涵蓋。
