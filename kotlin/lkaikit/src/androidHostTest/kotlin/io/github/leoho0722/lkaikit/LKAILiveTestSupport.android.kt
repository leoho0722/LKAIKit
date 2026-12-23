package io.github.leoho0722.lkaikit

import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.engine.okhttp.OkHttp
import org.junit.Assume

internal actual fun liveTestEngine(): HttpClientEngine = OkHttp.create()

internal actual fun liveTestApiKey(name: String): String? = System.getenv(name)?.takeIf { it.isNotEmpty() }

internal actual fun skipLiveTest(reason: String) {
    Assume.assumeTrue(reason, false)
}
