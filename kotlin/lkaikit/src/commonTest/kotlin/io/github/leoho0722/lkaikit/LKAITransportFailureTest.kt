package io.github.leoho0722.lkaikit

import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import io.github.leoho0722.lkaikit.anthropic.LKAnthropicTestEvents
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpStatusCode
import io.ktor.utils.io.ByteChannel
import io.ktor.utils.io.close
import io.ktor.utils.io.writeStringUtf8
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import kotlinx.io.IOException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertSame
import kotlin.test.assertTrue

class LKAITransportFailureTest {

    // spectra-scenario: kotlin-chat-client / Connection failure
    @Test
    fun stream_engine丟出IOException_丟出Transport且cause是原本的例外() = runTest {
        val failure = IOException("connection reset")
        val recording = LKAIRecordingEngine { throw failure }

        val error = assertFailsWith<LKAIException.Transport> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect()
        }

        assertSame(failure, error.cause)
        assertTrue(error.isRetryable)
    }

    // spectra-scenario: kotlin-chat-client / Failure while reading the body
    @Test
    fun stream_讀到一段文字後連線中斷_先交出文字再丟出Transport() = runTest {
        val body = ByteChannel()
        val recording = LKAIRecordingEngine { respond(body, HttpStatusCode.OK, serverSentEventHeaders) }
        val events = with(LKAnthropicTestEvents) { listOf(messageStart(), textBlockStart(), textDelta("Hi")) }
        launch {
            body.writeStringUtf8(serverSentEventBody(events))
            body.flush()
        }
        val received = mutableListOf<LKAIChatStreamEvent>()

        assertFailsWith<LKAIException.Transport> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect { event ->
                received += event
                // 以錯誤關閉時，通道裡還沒讀的資料會被丟棄，所以收到文字之後才關閉
                body.close(IOException("broken pipe"))
            }
        }

        assertEquals(listOf<LKAIChatStreamEvent>(LKAIChatStreamEvent.TextDelta("Hi")), received)
    }

    // spectra-scenario: kotlin-chat-client / Unexpected engine exception
    @Test
    fun stream_engine丟出非預期的例外_丟出InvalidResponse且cause是原本的例外() = runTest {
        val failure = IllegalStateException("boom")
        val recording = LKAIRecordingEngine { throw failure }

        val error = assertFailsWith<LKAIException.InvalidResponse> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect()
        }

        assertEquals("Unexpected error: IllegalStateException", error.reason)
        assertSame(failure, error.cause)
    }

    // spectra-scenario: kotlin-chat-client / Engine cancellation while the collector is active
    @Test
    fun stream_收集端沒有取消時engine丟出取消_丟出Transport() = runTest {
        val recording = LKAIRecordingEngine { throw CancellationException("engine closed") }

        val error = assertFailsWith<LKAIException.Transport> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect()
        }

        assertIs<CancellationException>(error.cause)
        assertTrue(error.isRetryable)
    }

    // spectra-scenario: kotlin-chat-client / An error that is not an exception
    @Test
    fun stream_engine丟出Error_原樣傳遞不轉成LKAIException() = runTest {
        val failure = AssertionError("engine bug")
        val recording = LKAIRecordingEngine { throw failure }

        val error = assertFailsWith<AssertionError> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect()
        }

        assertSame(failure, error)
    }
}
