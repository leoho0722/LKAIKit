package io.github.leoho0722.lkaikit.openai

import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIRecordingEngine
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIStreamOutcome
import io.github.leoho0722.lkaikit.LKAIUsage
import io.github.leoho0722.lkaikit.collectOutcome
import io.github.leoho0722.lkaikit.respondEvents
import io.github.leoho0722.lkaikit.validRequest
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import io.github.leoho0722.lkaikit.openai.LKOpenAITestEvents as Events

class LKOpenAIClientStreamTest {

    // spectra-scenario: kotlin-openai-provider / Skip lifecycle and reasoning events
    @Test
    fun stream_有生命週期與推理事件_只交出回答的文字後完成() = runTest {
        val events = client(
            Events.responseCreated(),
            Events.responseInProgress(),
            Events.outputItemAdded(),
            Events.reasoningSummaryTextDelta("Thinking"),
            Events.outputTextDelta("Hel"),
            Events.outputTextDelta("lo"),
            Events.outputTextDone(),
            Events.responseCompleted(),
        ).stream(validRequest).toList()

        assertEquals(
            listOf(
                LKAIChatStreamEvent.TextDelta("Hel"),
                LKAIChatStreamEvent.TextDelta("lo"),
                Events.finished(LKAIFinishReason.COMPLETED),
            ),
            events,
        )
    }

    // spectra-scenario: kotlin-openai-provider / Malformed events
    // spectra-scenario: kotlin-openai-provider / Malformed events / malformed data
    @Test
    fun stream_第一個事件格式錯誤_不交出文字並以格式錯誤失敗() = runTest {
        val malformedData = listOf(
            "not json",
            "[]",
            """{"delta":"Hel"}""",
            """{"type":"response.output_text.delta"}""",
            """{"type":"response.output_text.delta","delta":5}""",
            """{"type":"response.refusal.delta"}""",
            """{"type":"response.refusal.done"}""",
            """{"type":"response.completed"}""",
            """{"type":"response.completed","response":{"model":5}}""",
            """{"type":"response.completed","response":{"usage":{"input_tokens":"12","output_tokens":5}}}""",
            """{"type":"response.incomplete","response":{"incomplete_details":"max_output_tokens"}}""",
            """{"type":"response.failed","response":{"error":"server_error"}}""",
        )

        for (data in malformedData) {
            val outcome = client(Events.event(data), Events.outputTextDelta("Hel"), Events.responseCompleted()).collectOutcome()

            assertEquals(LKAIStreamOutcome(texts = emptyList(), end = "Malformed"), outcome, data)
        }
    }

    // spectra-scenario: kotlin-openai-provider / Ignore response fields that the event does not use
    // spectra-scenario: kotlin-openai-provider / Ignore response fields that the event does not use / fields that are not read
    @Test
    fun stream_用不到的欄位型別不符_不影響結果() = runTest {
        val cases = listOf(
            """{"type":"response.completed","response":{"error":"none","incomplete_details":"none"}}""" to "Finished(COMPLETED)",
            """{"type":"response.incomplete","response":{"error":"none","incomplete_details":{"reason":"max_output_tokens"}}}""" to
                "Finished(MAX_OUTPUT_TOKENS)",
            """{"type":"response.failed","response":{"model":5,"usage":"none","incomplete_details":"none",""" +
                """"error":{"code":"server_error","message":"Failed."}}}""" to
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
        )

        for ((data, expected) in cases) {
            assertEquals(expected, client(Events.event(data)).collectOutcome().end, data)
        }
    }

    // spectra-scenario: kotlin-openai-provider / Map terminal events
    // spectra-scenario: kotlin-openai-provider / Map terminal events / terminal events
    @Test
    fun stream_各種結束事件與拒答_第一個結束事件決定結果() = runTest {
        val completed = Events.responseCompleted()
        val maxOutputTokens = Events.responseIncomplete("max_output_tokens")
        // 拒答事件、第一個結束事件、預期的結果
        val cases = listOf(
            Triple(emptyList(), completed, "Finished(COMPLETED)"),
            Triple(
                listOf(Events.refusalDelta("I'm sorry,"), Events.refusalDelta(" I can't help with that.")),
                completed,
                "Refused(detail=I'm sorry, I can't help with that.)",
            ),
            Triple(listOf(Events.refusalDone("I can't help with that.")), completed, "Refused(detail=I can't help with that.)"),
            Triple(
                listOf(Events.refusalDelta(""), Events.refusalDone("I can't help with that.")),
                completed,
                "Refused(detail=I can't help with that.)",
            ),
            Triple(listOf(Events.refusalDelta("I'm sorry")), maxOutputTokens, "Refused(detail=I'm sorry)"),
            Triple(listOf(Events.refusalDelta("I'm sorry")), Events.responseCompleted(usage = "\"none\""), "Malformed"),
            Triple(emptyList(), maxOutputTokens, "Finished(MAX_OUTPUT_TOKENS)"),
            Triple(emptyList(), Events.responseIncomplete("content_filter"), "Refused(detail=content_filter)"),
            Triple(
                emptyList(),
                Events.responseIncomplete("max_messages"),
                "InvalidResponse(reason=Unexpected incomplete reason: max_messages)",
            ),
            Triple(
                emptyList(),
                Events.responseIncomplete(reason = null),
                "InvalidResponse(reason=The response was incomplete without a reason)",
            ),
        )

        for ((refusalEvents, terminalEvent, expected) in cases) {
            val events = listOf(Events.outputTextDelta("Hel")) + refusalEvents + terminalEvent + completed

            val outcome = client(*events.toTypedArray()).collectOutcome()

            val label = "${refusalEvents.map { it.data }} / ${terminalEvent.data}"
            assertEquals(LKAIStreamOutcome(texts = listOf("Hel"), end = expected), outcome, label)
        }
    }

    // spectra-scenario: kotlin-openai-provider / Map terminal events
    @Test
    fun stream_delta與done都有拒答文字_只用delta的文字() = runTest {
        val outcome = client(
            Events.refusalDelta("I can't"),
            Events.refusalDelta(" help."),
            Events.refusalDone("I can't help."),
            Events.responseCompleted(),
        ).collectOutcome()

        assertEquals("Refused(detail=I can't help.)", outcome.end)
    }

    // spectra-scenario: kotlin-openai-provider / Report the model of the finished response
    // spectra-scenario: kotlin-openai-provider / Report the model of the finished response / responding models
    @Test
    fun stream_結束事件的response有或沒有model_回應的模型是那個值或null() = runTest {
        val request = LKAIChatRequest(model = "gpt-6-luna", messages = validRequest.messages, maxOutputTokens = 1024)
        val cases = listOf("""{"model":"gpt-6-luna-2026-09-01"}""" to "gpt-6-luna-2026-09-01", "{}" to null)

        for ((response, expected) in cases) {
            val events = client(
                Events.responseCreated(),
                Events.event("""{"type":"response.completed","response":$response}"""),
            ).stream(request).toList()

            assertEquals(listOf(Events.finished(LKAIFinishReason.COMPLETED, respondingModel = expected)), events, response)
        }
    }

    // spectra-scenario: kotlin-openai-provider / Map the usage of the finished response
    // spectra-scenario: kotlin-openai-provider / Map the usage of the finished response / usage values
    @Test
    fun stream_各種用量_對應成結束事件的用量() = runTest {
        val cases = listOf(
            """{"input_tokens":120,"input_tokens_details":{"cached_tokens":100},"output_tokens":45,""" +
                """"output_tokens_details":{"reasoning_tokens":30},"total_tokens":165}""" to
                LKAIUsage(inputTokens = 120, outputTokens = 45, cachedInputTokens = 100, reasoningOutputTokens = 30),
            """{"input_tokens":12,"input_tokens_details":{"cached_tokens":0},"output_tokens":5,""" +
                """"output_tokens_details":{"reasoning_tokens":0},"total_tokens":17}""" to
                LKAIUsage(inputTokens = 12, outputTokens = 5, cachedInputTokens = 0, reasoningOutputTokens = 0),
            """{"input_tokens":12,"output_tokens":5,"total_tokens":17}""" to
                LKAIUsage(inputTokens = 12, outputTokens = 5, cachedInputTokens = null, reasoningOutputTokens = null),
            "null" to null,
            """{"output_tokens":5}""" to null,
            """{"input_tokens":12}""" to null,
        )

        for ((usage, expected) in cases) {
            val events = client(Events.responseCompleted(usage = usage)).stream(validRequest).toList()

            assertEquals(listOf(Events.finished(LKAIFinishReason.COMPLETED, usage = expected)), events, usage)
        }
    }

    // spectra-scenario: kotlin-openai-provider / Map the usage of the finished response
    @Test
    fun stream_達到輸出上限_結束事件一樣帶用量與回應的模型() = runTest {
        val data = """{"type":"response.incomplete","response":{"model":"gpt-6-luna-2026-09-01",""" +
            """"incomplete_details":{"reason":"max_output_tokens"},"usage":{"input_tokens":12,"output_tokens":5}}}"""

        val events = client(Events.event(data)).stream(validRequest).toList()

        val usage = LKAIUsage(inputTokens = 12, outputTokens = 5, cachedInputTokens = null, reasoningOutputTokens = null)
        assertEquals(listOf(Events.finished(LKAIFinishReason.MAX_OUTPUT_TOKENS, usage = usage)), events)
    }

    /** 以一次回應 [events] 的 engine 建立的 client。 */
    private fun client(vararg events: LKAIServerSentEvent): LKOpenAIClient =
        LKOpenAIClient(apiKey = "test-key", engine = LKAIRecordingEngine { respondEvents(events.toList()) }.engine)
}
