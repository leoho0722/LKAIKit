package io.github.leoho0722.lkaikit

import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.runTest
import java.nio.channels.UnresolvedAddressException
import kotlin.test.Test
import kotlin.test.assertFailsWith
import kotlin.test.assertSame

class LKAIUnresolvedAddressAndroidTest {

    // spectra-scenario: kotlin-chat-client / Unresolved host on the JVM and Android
    @Test
    fun stream_engine丟出UnresolvedAddressException_丟出Transport且cause是原本的例外() = runTest {
        val failure = UnresolvedAddressException()
        val recording = LKAIRecordingEngine { throw failure }

        val error = assertFailsWith<LKAIException.Transport> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect()
        }

        assertSame(failure, error.cause)
    }
}
