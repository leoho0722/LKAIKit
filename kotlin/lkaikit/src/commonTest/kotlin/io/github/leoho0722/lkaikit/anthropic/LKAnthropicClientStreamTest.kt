package io.github.leoho0722.lkaikit.anthropic

import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIRecordingEngine
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIUsage
import io.github.leoho0722.lkaikit.respondEvents
import io.github.leoho0722.lkaikit.serverSentEventBody
import io.github.leoho0722.lkaikit.serverSentEventHeaders
import io.github.leoho0722.lkaikit.validRequest
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpStatusCode
import io.ktor.utils.io.ByteChannel
import io.ktor.utils.io.writeFully
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.yield
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue
import io.github.leoho0722.lkaikit.anthropic.LKAnthropicTestEvents as Events

class LKAnthropicClientStreamTest {

    // spectra-scenario: kotlin-chat-client / Emit text pieces then one finish event
    @Test
    fun stream_文字Hel與lo後正常結束_依序交出兩段文字與完成事件() = runTest {
        val events = collect(Events.completeStream("Hel", "lo"))

        assertEquals(
            listOf(
                LKAIChatStreamEvent.TextDelta("Hel"),
                LKAIChatStreamEvent.TextDelta("lo"),
                Events.finished(LKAIFinishReason.COMPLETED),
            ),
            events,
        )
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun stream_三種行尾與任意切塊_交出相同的事件() = runTest {
        val stream = listOf(
            Events.messageStart(),
            Events.textBlockStart(),
            Events.textDelta("中文 Hi"),
            Events.textDelta("\uD83D\uDE00"),
            Events.blockStop(),
            Events.messageDelta("end_turn"),
            Events.messageStop(),
        )
        val expected = listOf(
            LKAIChatStreamEvent.TextDelta("中文 Hi"),
            LKAIChatStreamEvent.TextDelta("\uD83D\uDE00"),
            Events.finished(LKAIFinishReason.COMPLETED),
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

    // spectra-scenario: kotlin-anthropic-provider / Skip thinking deltas and ping events
    @Test
    fun stream_有思考區塊與ping_只交出文字區塊的文字後完成() = runTest {
        val events = collect(
            listOf(
                Events.messageStart(),
                Events.thinkingBlockStart(index = 0),
                Events.thinkingDelta(index = 0),
                Events.blockStop(index = 0),
                Events.ping(),
                Events.textBlockStart(index = 1),
                Events.textDelta("Hel", index = 1),
                Events.textDelta("lo", index = 1),
                Events.blockStop(index = 1),
                Events.messageDelta("end_turn"),
                Events.messageStop(),
            ),
        )

        assertEquals(
            listOf(
                LKAIChatStreamEvent.TextDelta("Hel"),
                LKAIChatStreamEvent.TextDelta("lo"),
                Events.finished(LKAIFinishReason.COMPLETED),
            ),
            events,
        )
    }

    // spectra-scenario: kotlin-anthropic-provider / Skip thinking deltas and ping events
    @Test
    fun stream_有signatureDelta與不認得的事件_略過後照常交出文字() = runTest {
        val events = collect(
            listOf(
                Events.messageStart(),
                Events.signatureDelta(),
                LKAIServerSentEvent(event = "brand_new_event", data = """{"type":"brand_new_event","value":1}"""),
                Events.textBlockStart(),
                Events.textDelta("Hi"),
                Events.blockStop(),
                Events.messageDelta("end_turn"),
                Events.messageStop(),
            ),
        )

        assertEquals(listOf(LKAIChatStreamEvent.TextDelta("Hi"), Events.finished(LKAIFinishReason.COMPLETED)), events)
    }

    // spectra-scenario: kotlin-anthropic-provider / Malformed events
    // spectra-scenario: kotlin-anthropic-provider / Malformed events / malformed data
    @Test
    fun stream_第一個事件格式錯誤_丟出InvalidResponse() = runTest {
        val malformedData = listOf(
            "not json",
            """{"index":0}""",
            """{"type":"content_block_delta","index":0,"delta":{"type":"text_delta"}}""",
            """{"type":"message_start"}""",
            """{"type":"message_delta","usage":{"output_tokens":5}}""",
            """{"type":"message_delta","delta":{"stop_reason":null},"usage":{"output_tokens":"5"}}""",
        )

        for (data in malformedData) {
            val error = assertFailsWith<LKAIException.InvalidResponse>(data) {
                collect(listOf(LKAIServerSentEvent(event = "message", data = data)) + Events.completeStream("Hi"))
            }

            assertTrue(error.reason.startsWith("Malformed stream event"), "「$data」的 reason 是「${error.reason}」")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Report the model of message_start
    @Test
    fun stream_messageStart的模型是claudeHaiku_結束事件帶回應的模型() = runTest {
        val events = collect(
            listOf(
                Events.messageStart(model = "claude-haiku-5-5"),
                Events.textBlockStart(),
                Events.textDelta("Hi"),
                Events.blockStop(),
                Events.messageDelta("end_turn"),
                Events.messageStop(),
            ),
        )

        assertEquals(Events.finished(LKAIFinishReason.COMPLETED, respondingModel = "claude-haiku-5-5"), events.last())
    }

    // spectra-scenario: kotlin-anthropic-provider / Report the model of message_start
    @Test
    fun stream_messageStart沒有model_回應的模型為null() = runTest {
        val events = collect(
            listOf(Events.messageStartWithoutModel(), Events.messageDelta("end_turn"), Events.messageStop()),
        )

        assertEquals(listOf(Events.finished(LKAIFinishReason.COMPLETED, respondingModel = null)), events)
    }

    // spectra-scenario: kotlin-anthropic-provider / Report the model of message_start
    @Test
    fun stream_有fallback區塊_不交出事件也不改變回應的模型() = runTest {
        val events = collect(
            listOf(
                Events.messageStart(model = "claude-opus-5-5"),
                Events.fallbackBlockStart(index = 0, from = "claude-opus-5-5", to = "claude-sonnet-5-5"),
                Events.blockStop(index = 0),
                Events.textBlockStart(index = 1),
                Events.textDelta("Hi", index = 1),
                Events.blockStop(index = 1),
                Events.messageDelta("end_turn"),
                Events.messageStop(),
            ),
        )

        assertEquals(
            listOf(
                LKAIChatStreamEvent.TextDelta("Hi"),
                Events.finished(LKAIFinishReason.COMPLETED, respondingModel = "claude-opus-5-5"),
            ),
            events,
        )
    }

    // spectra-scenario: kotlin-anthropic-provider / Map stop reasons
    // spectra-scenario: kotlin-anthropic-provider / Map stop reasons / stop reasons
    @Test
    fun stream_各種stopReason_交出對應的結束事件或丟出對應的錯誤() = runTest {
        // stop_reason、stop_details（null 表示沒有這個鍵）、預期的結果
        val cases = listOf(
            Triple("end_turn", null, "Finished(COMPLETED)"),
            Triple("stop_sequence", null, "Finished(COMPLETED)"),
            Triple("max_tokens", null, "Finished(MAX_OUTPUT_TOKENS)"),
            Triple("model_context_window_exceeded", null, "Finished(CONTEXT_WINDOW_EXCEEDED)"),
            Triple("refusal", """{"type":"refusal","category":"cyber"}""", "Refused(detail=cyber)"),
            Triple("refusal", null, "Refused(detail=null)"),
            Triple("refusal", """{"type":"refusal","category":null}""", "Refused(detail=null)"),
            Triple("tool_use", null, "InvalidResponse(reason=Unexpected stop reason: tool_use)"),
        )

        for ((stopReason, stopDetails, expected) in cases) {
            val outcome = outcome(
                listOf(
                    Events.messageStart(),
                    Events.messageDelta(stopReason, stopDetails = stopDetails),
                    Events.messageStop(),
                ),
            )

            assertEquals(expected, outcome, "stop_reason $stopReason，stop_details $stopDetails")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / A later null stop reason keeps the earlier one
    @Test
    fun stream_後面的messageDelta的stopReason為null_沿用前面的結束原因() = runTest {
        val events = collect(
            listOf(
                Events.messageStart(),
                Events.messageDelta("max_tokens"),
                Events.messageDelta(null),
                Events.messageStop(),
            ),
        )

        assertEquals(listOf(Events.finished(LKAIFinishReason.MAX_OUTPUT_TOKENS)), events)
    }

    // spectra-scenario: kotlin-anthropic-provider / Finish without a stop reason
    @Test
    fun stream_沒有回報stopReason就messageStop_丟出InvalidResponse() = runTest {
        val error = assertFailsWith<LKAIException.InvalidResponse> {
            collect(listOf(Events.messageStart(), Events.messageStop()))
        }

        assertEquals("The stream reported no stop reason", error.reason)
    }

    // spectra-scenario: kotlin-anthropic-provider / Combine usage from the start and delta events
    // spectra-scenario: kotlin-anthropic-provider / Combine usage from the start and delta events / usage combinations
    @Test
    fun stream_開頭與messageDelta回報的用量_合併成結束事件的用量() = runTest {
        // message_start 的 usage（null 表示沒有）、message_delta 的 usage、預期的用量
        val cases = listOf(
            Triple(
                """{"input_tokens":10,"cache_creation_input_tokens":5,"cache_read_input_tokens":20,"output_tokens":1}""",
                """{"output_tokens":7}""",
                LKAIUsage(inputTokens = 35, outputTokens = 7, cachedInputTokens = 20, reasoningOutputTokens = null),
            ),
            Triple(
                """{"input_tokens":12}""",
                """{"output_tokens":120,"output_tokens_details":{"thinking_tokens":100}}""",
                LKAIUsage(inputTokens = 12, outputTokens = 120, cachedInputTokens = null, reasoningOutputTokens = 100),
            ),
            Triple(
                null,
                """{"input_tokens":12,"cache_read_input_tokens":null,"output_tokens":30}""",
                LKAIUsage(inputTokens = 12, outputTokens = 30, cachedInputTokens = null, reasoningOutputTokens = null),
            ),
            Triple(null, """{"output_tokens":5}""", null),
        )

        for ((startUsage, deltaUsage, expected) in cases) {
            val events = collect(
                listOf(
                    Events.messageStart(usage = startUsage),
                    Events.messageDelta("end_turn", usage = deltaUsage),
                    Events.messageStop(),
                ),
            )

            assertEquals(listOf(Events.finished(LKAIFinishReason.COMPLETED, usage = expected)), events, "$startUsage / $deltaUsage")
        }
    }

    // spectra-scenario: kotlin-chat-client / Usage without cache or reasoning details
    @Test
    fun stream_用量沒有快取與思考欄位_結束事件的快取與推理為null() = runTest {
        val events = collect(
            listOf(
                Events.messageStart(usage = """{"input_tokens":10,"output_tokens":1}"""),
                Events.messageDelta("end_turn", usage = """{"output_tokens":5}"""),
                Events.messageStop(),
            ),
        )

        assertEquals(
            Events.finished(LKAIFinishReason.COMPLETED, usage = LKAIUsage(10, 5, null, null)),
            events.single(),
        )
    }

    // spectra-scenario: kotlin-chat-client / Emit text pieces then one finish event
    @Test
    fun stream_messageStop之後還有內容_交出結束事件後就結束且不讀之後的內容() = runTest {
        val events = collect(
            Events.completeStream("Hi") +
                listOf(Events.textDelta("after"), LKAIServerSentEvent(event = "message", data = "not json")),
        )

        assertEquals(listOf(LKAIChatStreamEvent.TextDelta("Hi"), Events.finished(LKAIFinishReason.COMPLETED)), events)
    }

    /** 以一次回應整串事件的 engine 收集串流。 */
    private suspend fun collect(events: List<LKAIServerSentEvent>): List<LKAIChatStreamEvent> {
        val recording = LKAIRecordingEngine { respondEvents(events) }
        return LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).toList()
    }

    /** 收集串流，把結果寫成文字：結束事件寫結束原因，錯誤寫種類與欄位。 */
    private suspend fun outcome(events: List<LKAIServerSentEvent>): String = try {
        when (val last = collect(events).last()) {
            is LKAIChatStreamEvent.Finished -> "Finished(${last.completion.finishReason})"
            else -> "unexpected last event $last"
        }
    } catch (error: LKAIException.Refused) {
        "Refused(detail=${error.detail})"
    } catch (error: LKAIException.InvalidResponse) {
        "InvalidResponse(reason=${error.reason})"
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
        return LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).toList()
    }
}
