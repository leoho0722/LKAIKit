# LKAIKit（Kotlin）的版本紀錄

發佈到 Maven Central 的 `io.github.leoho0722:lkaikit` 每一版的變更，新的在上面。發佈日期以 `kmp-<版號>` tag 為準。破壞公開 API 或提高取用端最低需求的變更標明「**破壞性**」；升版時條目由發版流程自動加上，內容和 GitHub Release 相同；自己指定版號時要在同一個 PR 先寫好，見 `README.md` 的「發佈」。

## 0.1.0

第一版，移植自 Swift 版 `0.3.1` 的共同流程與 Anthropic。

- `LKAnthropicClient(apiKey, engine)`：`stream` 回傳冷的 `Flow`，依序交出 `TextDelta` 與一次 `Finished`；`invoke` 彙整成 `LKAIChatResponse`。HTTP 層是 App 傳入的 Ktor `HttpClientEngine`。
- 錯誤一律是 `LKAIException`，種類對應 Swift 版的 `LKAIError`；取消收集時 `CancellationException` 原樣傳遞。
- target：Android（minSdk 31）、JVM 17、`iosArm64`、`iosSimulatorArm64`。取用端需要 Kotlin 2.5.0 以上。
