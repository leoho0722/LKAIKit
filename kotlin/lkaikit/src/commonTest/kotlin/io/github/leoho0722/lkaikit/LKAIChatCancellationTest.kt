package io.github.leoho0722.lkaikit

import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import io.github.leoho0722.lkaikit.anthropic.LKAnthropicTestEvents
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpStatusCode
import io.ktor.utils.io.ByteChannel
import io.ktor.utils.io.writeStringUtf8
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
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

class LKAIChatCancellationTest {

    // spectra-scenario: kotlin-chat-client / Cancel while the response body is streaming
    @Test
    fun stream_收到第一段文字後取消收集_回應通道被取消且收集以取消結束() = runTest {
        val body = ByteChannel()
        val recording = LKAIRecordingEngine { respond(body, HttpStatusCode.OK, serverSentEventHeaders) }
        val events = with(LKAnthropicTestEvents) { listOf(messageStart(), textBlockStart(), textDelta("Hi")) }
        val receivedText = CompletableDeferred<Unit>()
        val thrown = CompletableDeferred<Throwable?>()
        val job = launch {
            try {
                LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect { event ->
                    if (event is LKAIChatStreamEvent.TextDelta) receivedText.complete(Unit)
                }
                thrown.complete(null)
            } catch (error: Throwable) {
                thrown.complete(error)
                throw error
            }
        }
        body.writeStringUtf8(serverSentEventBody(events))
        body.flush()

        receivedText.await()
        job.cancelAndJoin()

        assertIs<CancellationException>(thrown.await())
        assertTrue(job.isCancelled)
        assertTrue(body.isClosedForWrite, "回應通道沒有被取消")
    }

    // spectra-scenario: kotlin-chat-client / Cancel before the response arrives
    @Test
    fun stream_回應前取消收集_engine的handler被取消且收集以取消結束() = runTest {
        val handlerStarted = CompletableDeferred<Unit>()
        val handlerCancelled = CompletableDeferred<Throwable>()
        val recording = LKAIRecordingEngine {
            handlerStarted.complete(Unit)
            try {
                awaitCancellation()
            } catch (error: CancellationException) {
                handlerCancelled.complete(error)
                throw error
            }
        }
        val thrown = CompletableDeferred<Throwable?>()
        val job = launch {
            try {
                LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect()
                thrown.complete(null)
            } catch (error: Throwable) {
                thrown.complete(error)
                throw error
            }
        }

        handlerStarted.await()
        job.cancelAndJoin()

        assertIs<CancellationException>(handlerCancelled.await())
        assertIs<CancellationException>(thrown.await())
        assertTrue(job.isCancelled)
    }

    // spectra-scenario: kotlin-chat-client / An exception thrown by the collector
    @Test
    fun stream_收集端收到文字時丟出IOException_原樣丟出而不是Transport() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }
        val downstream = IOException("downstream")

        val error = assertFailsWith<IOException> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect { event ->
                if (event is LKAIChatStreamEvent.TextDelta) throw downstream
            }
        }

        assertSame(downstream, error)
        assertEquals(1, recording.requests.size)
    }
}
