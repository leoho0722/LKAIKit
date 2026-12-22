package io.github.leoho0722.lkaikit

import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.engine.darwin.Darwin
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.toKString
import platform.posix.getenv

internal actual fun liveTestEngine(): HttpClientEngine = Darwin.create()

@OptIn(ExperimentalForeignApi::class)
internal actual fun liveTestApiKey(): String? = getenv("LKAI_ANTHROPIC_API_KEY")?.toKString()?.takeIf { it.isNotEmpty() }

internal actual fun skipLiveTest(reason: String) {
    // Kotlin/Native 的 kotlin.test 沒有略過的 API，只能直接結束，報告會算成通過
    println("live test skipped: $reason")
}
