package io.github.leoho0722.lkaikit

import io.ktor.client.engine.HttpClientEngine

/** 實際 API 測試用的平台 engine：JVM 與 Android host 是 OkHttp，iOS 是 Darwin。呼叫端負責關閉。 */
internal expect fun liveTestEngine(): HttpClientEngine

/** 測試程序的環境變數 `LKAI_ANTHROPIC_API_KEY`；沒有設定或是空字串時是 `null`。 */
internal expect fun liveTestApiKey(): String?

/** 沒有金鑰時結束測試：JVM 與 Android host 以 JUnit 4 的 `Assume` 顯示為略過，iOS 只印出 [reason] 後返回。 */
internal expect fun skipLiveTest(reason: String)
