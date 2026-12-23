package io.github.leoho0722.lkaikit

import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpStatusCode
import io.ktor.utils.io.ByteChannel
import io.ktor.utils.io.writeFully
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.yield
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs

class LKAIHttpExchangeTest {

    // spectra-scenario: kotlin-chat-client / The engine stays usable after a collection
    @Test
    fun stream_同一個engine連續收集兩次到結束_兩次都交出結束事件() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAIFakeEvents.completeStream("Hi")) }
        val client = LKAIFakeChatClient(recording.engine)

        val first = client.stream(validRequest).toList()
        val second = client.stream(validRequest).toList()

        assertIs<LKAIChatStreamEvent.Finished>(first.last())
        assertIs<LKAIChatStreamEvent.Finished>(second.last())
        assertEquals(2, recording.requests.size)
    }

    // spectra-scenario: kotlin-chat-client / Do not follow a redirect
    @Test
    fun stream_回應307轉址_不跟隨且以無法解讀的回應失敗() = runTest {
        val recording = LKAIRecordingEngine {
            respondStatus(307, headers = mapOf("location" to "https://example.com/elsewhere"))
        }

        val error = assertFailsWith<LKAIException.InvalidResponse> {
            LKAIFakeChatClient(recording.engine).stream(validRequest).collect()
        }

        assertEquals(1, recording.requests.size)
        assertEquals("Unexpected HTTP status 307", error.reason)
    }

    // spectra-scenario: kotlin-chat-client / Read at most 65,536 bytes of an error body
    // spectra-scenario: kotlin-chat-client / Read at most 65,536 bytes of an error body / error body sizes
    @Test
    fun stream_錯誤內容剛好與超過65536位元組_只讀前65536位元組再分類() = runTest {
        // 錯誤內容的位元組數、預期的錯誤（null 表示預期 developerMessage 是 message 本身）
        val cases = listOf(65_536 to null, 65_537 to "InvalidRequest(developerMessage=null)")

        for ((size, expected) in cases) {
            val prefix = """{"message":""""
            val suffix = """"}"""
            val message = "a".repeat(size - prefix.length - suffix.length)
            val body = prefix + message + suffix
            assertEquals(size, body.encodeToByteArray().size)
            val recording = LKAIRecordingEngine { respondStatus(400, body = body) }

            val error = assertFailsWith<LKAIException> {
                LKAIFakeChatClient(recording.engine).stream(validRequest).collect()
            }

            assertEquals(expected ?: "InvalidRequest(developerMessage=$message)", error.describe(), "錯誤內容 $size 位元組")
        }
    }

    // spectra-scenario: kotlin-chat-client / Parse the same events from different line endings
    @Test
    fun stream_三種行尾與任意切塊_交出相同的事件() = runTest {
        val stream = LKAIFakeEvents.completeStream("中文 Hi", "\uD83D\uDE00")
        val expected = listOf(
            LKAIChatStreamEvent.TextDelta("中文 Hi"),
            LKAIChatStreamEvent.TextDelta("\uD83D\uDE00"),
            LKAIChatStreamEvent.Finished(LKAIChatCompletion(LKAIFinishReason.COMPLETED, usage = null, respondingModel = null)),
        )

        for (lineEnding in listOf("\n", "\r\n", "\r")) {
            // 一個位元組一塊時，多位元組字元與 CRLF 都會被切在兩塊之間
            for (chunkSize in listOf(1, 2, 5, Int.MAX_VALUE)) {
                val bytes = serverSentEventBody(stream, lineEnding).encodeToByteArray()

                val events = collectChunked(bytes, chunkSize)

                val label = "行尾 ${lineEnding.replace("\r", "CR").replace("\n", "LF")}，每塊 $chunkSize 個位元組"
                assertEquals(expected, events, label)
            }
        }
    }

    /** 以每次寫入 [chunkSize] 個位元組、寫完就 flush 的回應內容收集串流。 */
    private suspend fun TestScope.collectChunked(bytes: ByteArray, chunkSize: Int): List<LKAIChatStreamEvent> {
        val body = ByteChannel()
        backgroundScope.launch {
            var start = 0
            while (start < bytes.size) {
                val end = minOf(bytes.size, start + minOf(chunkSize, bytes.size))
                body.writeFully(bytes, start, end)
                body.flush()
                yield()
                start = end
            }
            body.flushAndClose()
        }
        val recording = LKAIRecordingEngine { respond(body, HttpStatusCode.OK, serverSentEventHeaders) }
        return LKAIFakeChatClient(recording.engine).stream(validRequest).toList()
    }
}
