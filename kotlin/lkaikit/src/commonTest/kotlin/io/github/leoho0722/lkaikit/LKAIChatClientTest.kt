package io.github.leoho0722.lkaikit

import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import io.github.leoho0722.lkaikit.anthropic.LKAnthropicTestEvents
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class LKAIChatClientTest {

    private val completed = LKAIChatCompletion(LKAIFinishReason.COMPLETED, usage = null, respondingModel = null)

    // spectra-scenario: kotlin-chat-client / Calling stream does not send a request
    @Test
    fun stream_呼叫後不收集_不送出請求() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }

        LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest)

        assertEquals(0, recording.requests.size)
    }

    // spectra-scenario: kotlin-chat-client / Each collection sends one request
    @Test
    fun stream_同一個Flow收集兩次_送出兩個請求() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }
        val flow = LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest)

        flow.collect()
        flow.collect()

        assertEquals(2, recording.requests.size)
    }

    // spectra-scenario: kotlin-chat-client / Concatenate the streamed text
    @Test
    fun invoke_串流交出兩段文字與完成事件_回傳串接的文字與結束資訊() = runTest {
        val client = FlowClient(
            flowOf(
                LKAIChatStreamEvent.TextDelta("Hel"),
                LKAIChatStreamEvent.TextDelta("lo"),
                LKAIChatStreamEvent.Finished(completed),
            ),
        )

        val response = client.invoke(validRequest)

        assertEquals(LKAIChatResponse(text = "Hello", completion = completed), response)
    }

    // spectra-scenario: kotlin-chat-client / Concatenate the streamed text
    @Test
    fun invoke_Anthropic串流交出兩段文字_回傳串接的文字與完成() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hel", "lo")) }

        val response = LKAnthropicClient(apiKey = "test-key", engine = recording.engine).invoke(validRequest)

        assertEquals("Hello", response.text)
        assertEquals(LKAIFinishReason.COMPLETED, response.completion.finishReason)
        assertEquals(1, recording.requests.size)
    }

    // spectra-scenario: kotlin-chat-client / A stream that ends without a finish event
    @Test
    fun invoke_測試替身沒有結束事件就結束_丟出InvalidResponse() = runTest {
        val client = FlowClient(flowOf(LKAIChatStreamEvent.TextDelta("Hel")))

        val error = assertFailsWith<LKAIException.InvalidResponse> { client.invoke(validRequest) }

        assertEquals("Stream ended before a finish event", error.reason)
    }

    // spectra-scenario: kotlin-chat-client / A refusal after some text
    @Test
    fun invoke_交出文字後拒答_丟出Refused() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Sure", stopReason = "refusal")) }

        assertFailsWith<LKAIException.Refused> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).invoke(validRequest)
        }
    }

    // spectra-scenario: kotlin-chat-client / A test double built from flowOf
    @Test
    fun invoke_以flowOf建立的測試替身_回傳替身的文字() = runTest {
        val client = FlowClient(flowOf(LKAIChatStreamEvent.TextDelta("A"), LKAIChatStreamEvent.Finished(completed)))

        val response = client.invoke(validRequest)

        assertEquals("A", response.text)
    }

    // spectra-scenario: kotlin-chat-client / Ignore events after the finish event
    @Test
    fun invoke_測試替身在結束事件之後還有文字_只串接結束事件之前的文字() = runTest {
        val client = FlowClient(
            flowOf(
                LKAIChatStreamEvent.TextDelta("A"),
                LKAIChatStreamEvent.Finished(completed),
                LKAIChatStreamEvent.TextDelta("B"),
            ),
        )

        val response = client.invoke(validRequest)

        assertEquals("A", response.text)
    }

    // spectra-scenario: kotlin-chat-client / Body ends without a finish event
    @Test
    fun stream_回應內容只有一段文字就結束_交出文字後丟出InvalidResponse() = runTest {
        val events = with(LKAnthropicTestEvents) { listOf(messageStart(), textBlockStart(), textDelta("Hi")) }
        val recording = LKAIRecordingEngine { respondEvents(events) }
        val received = mutableListOf<LKAIChatStreamEvent>()

        val error = assertFailsWith<LKAIException.InvalidResponse> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect { received += it }
        }

        assertEquals(listOf<LKAIChatStreamEvent>(LKAIChatStreamEvent.TextDelta("Hi")), received)
        assertEquals("Stream ended before a finish event", error.reason)
    }

    /** 只覆寫 `stream` 的測試替身，`invoke` 用預設實作。 */
    private class FlowClient(private val events: Flow<LKAIChatStreamEvent>) : LKAIChatClient {
        override fun stream(request: LKAIChatRequest): Flow<LKAIChatStreamEvent> = events
    }
}
