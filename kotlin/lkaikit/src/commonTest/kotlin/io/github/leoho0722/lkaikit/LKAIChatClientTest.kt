package io.github.leoho0722.lkaikit

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull

class LKAIChatClientTest {

    private val completed = LKAIChatCompletion(LKAIFinishReason.COMPLETED, usage = null, respondingModel = null)

    // spectra-scenario: kotlin-chat-client / Calling stream does not send a request
    @Test
    fun stream_呼叫後不收集_不送出請求() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAIFakeEvents.completeStream("Hi")) }

        LKAIFakeChatClient(recording.engine).stream(validRequest)

        assertEquals(0, recording.requests.size)
    }

    // spectra-scenario: kotlin-chat-client / Each collection sends one request
    @Test
    fun stream_同一個Flow收集兩次_送出兩個請求() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAIFakeEvents.completeStream("Hi")) }
        val flow = LKAIFakeChatClient(recording.engine).stream(validRequest)

        flow.collect()
        flow.collect()

        assertEquals(2, recording.requests.size)
    }

    // spectra-scenario: kotlin-chat-client / Emit text pieces then one finish event
    @Test
    fun stream_文字Hel與lo後正常結束_依序交出兩段文字與完成事件() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAIFakeEvents.completeStream("Hel", "lo")) }

        val events = LKAIFakeChatClient(recording.engine).stream(validRequest).toList()

        assertEquals(
            listOf(
                LKAIChatStreamEvent.TextDelta("Hel"),
                LKAIChatStreamEvent.TextDelta("lo"),
                LKAIChatStreamEvent.Finished(completed),
            ),
            events,
        )
    }

    // spectra-scenario: kotlin-chat-client / Emit text pieces then one finish event
    @Test
    fun stream_結束事件之後還有內容_交出結束事件後就結束且不讀之後的內容() = runTest {
        val afterFinish = listOf(LKAIFakeEvents.text("after"), LKAIServerSentEvent(event = "message", data = "not json"))
        val recording = LKAIRecordingEngine { respondEvents(LKAIFakeEvents.completeStream("Hi") + afterFinish) }

        val events = LKAIFakeChatClient(recording.engine).stream(validRequest).toList()

        assertEquals(listOf(LKAIChatStreamEvent.TextDelta("Hi"), LKAIChatStreamEvent.Finished(completed)), events)
    }

    // spectra-scenario: kotlin-chat-client / Usage without cache or reasoning details
    @Test
    fun stream_用量沒有快取與推理_結束事件的快取與推理為null() = runTest {
        val finish = LKAIFakeEvents.finish(usage = LKAIUsage(10, 5, cachedInputTokens = null, reasoningOutputTokens = null))
        val recording = LKAIRecordingEngine { respondEvents(listOf(finish)) }

        val events = LKAIFakeChatClient(recording.engine).stream(validRequest).toList()

        val finished = assertIs<LKAIChatStreamEvent.Finished>(events.single())
        val usage = assertNotNull(finished.completion.usage)
        assertEquals(10, usage.inputTokens)
        assertEquals(5, usage.outputTokens)
        assertNull(usage.cachedInputTokens)
        assertNull(usage.reasoningOutputTokens)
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
    fun invoke_串流的回應有兩段文字_回傳串接的文字與完成() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAIFakeEvents.completeStream("Hel", "lo")) }

        val response = LKAIFakeChatClient(recording.engine).invoke(validRequest)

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
        val recording = LKAIRecordingEngine { respondEvents(listOf(LKAIFakeEvents.text("Sure"), LKAIFakeEvents.refusal())) }

        assertFailsWith<LKAIException.Refused> {
            LKAIFakeChatClient(recording.engine).invoke(validRequest)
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
        val events = listOf(LKAIFakeEvents.text("Hi"))
        val recording = LKAIRecordingEngine { respondEvents(events) }
        val received = mutableListOf<LKAIChatStreamEvent>()

        val error = assertFailsWith<LKAIException.InvalidResponse> {
            LKAIFakeChatClient(recording.engine).stream(validRequest).collect { received += it }
        }

        assertEquals(listOf<LKAIChatStreamEvent>(LKAIChatStreamEvent.TextDelta("Hi")), received)
        assertEquals("Stream ended before a finish event", error.reason)
    }

    /** 只覆寫 `stream` 的測試替身，`invoke` 用預設實作。 */
    private class FlowClient(private val events: Flow<LKAIChatStreamEvent>) : LKAIChatClient {
        override fun stream(request: LKAIChatRequest): Flow<LKAIChatStreamEvent> = events
    }
}
