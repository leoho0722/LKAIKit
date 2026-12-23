package io.github.leoho0722.lkaikit.gemini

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
import io.github.leoho0722.lkaikit.gemini.LKGeminiTestEvents as Events

class LKGeminiClientStreamTest {

    // spectra-scenario: kotlin-gemini-provider / Skip lifecycle and thought events
    @Test
    fun stream_有生命週期與思考與搜尋步驟_只交出回答步驟的文字後完成() = runTest {
        val events = client(
            Events.interactionCreated(),
            Events.interactionStatusUpdate("in_progress"),
            Events.stepStart(0, "thought"),
            Events.thoughtSignatureDelta(0),
            Events.stepDelta(0, "Thinking"),
            Events.stepStop(0),
            Events.stepStart(1, "model_output"),
            Events.stepDelta(1, "Hel"),
            Events.stepDelta(1, "lo"),
            Events.stepStop(1),
            Events.stepStart(2, "google_search_call", content = """{"queries":["sky colour"]}"""),
            Events.googleSearchResultDelta(2),
            Events.stepStop(2),
            Events.stepDelta(5, "Orphan"),
            Events.interactionCompleted(),
        ).stream(validRequest).toList()

        assertEquals(helloEvents, events)
    }

    // spectra-scenario: kotlin-gemini-provider / Deliver text carried by the start of a model output step
    @Test
    fun stream_回答步驟開始時就帶著文字_先交出那段文字再交出增量() = runTest {
        val events = client(
            Events.stepStart(0, "thought", summary = """[{"type":"text","text":"Thinking"}]"""),
            Events.stepStop(0),
            Events.stepStart(1, "model_output", content = """[{"type":"text","text":"Hel"},{"type":"image","data":"aGk="}]"""),
            Events.stepDelta(1, "lo"),
            Events.stepStop(1),
            Events.interactionCompleted(),
        ).stream(validRequest).toList()

        assertEquals(helloEvents, events)
    }

    // spectra-scenario: kotlin-gemini-provider / An index started again with another step type
    @Test
    fun stream_同一個index以思考步驟重新開始_之後的增量不交出() = runTest {
        val events = client(
            Events.stepStart(0, "model_output"),
            Events.stepDelta(0, "Hel"),
            Events.stepStart(0, "thought"),
            Events.stepDelta(0, "Thinking"),
            Events.interactionCompleted(),
        ).stream(validRequest).toList()

        assertEquals(listOf(LKAIChatStreamEvent.TextDelta("Hel"), Events.finished(LKAIFinishReason.COMPLETED)), events)
    }

    // spectra-scenario: kotlin-gemini-provider / Malformed events
    // spectra-scenario: kotlin-gemini-provider / Malformed events / malformed data
    @Test
    fun stream_事件格式錯誤_不交出文字並以格式錯誤失敗() = runTest {
        val malformedData = listOf(
            "not json",
            "[]",
            """{"index":2,"step":{"type":"model_output"}}""",
            """{"event_type":"step.start","step":{"type":"model_output"}}""",
            """{"event_type":"step.start","index":"2","step":{"type":"model_output"}}""",
            """{"event_type":"step.start","index":2,"step":{}}""",
            """{"event_type":"step.start","index":2,"step":{"type":"model_output","content":[{"type":"text"}]}}""",
            """{"event_type":"step.start","index":2,"step":{"type":"model_output","content":"Hel"}}""",
            """{"event_type":"step.start","index":2,"step":{"type":"model_output","content":["Hel"]}}""",
            """{"event_type":"step.start","index":2,"step":{"type":"model_output","content":[{"text":"Hel"}]}}""",
            """{"event_type":"step.delta","delta":{"type":"text","text":"x"}}""",
            """{"event_type":"step.delta","index":1,"delta":{"text":"x"}}""",
            """{"event_type":"step.delta","index":1,"delta":{"type":"text"}}""",
            """{"event_type":"step.delta","index":3,"delta":{"type":"text","text":5}}""",
            """{"event_type":"step.delta","index":3,"delta":{"type":"text","text":null}}""",
        )

        for (data in malformedData) {
            val outcome = client(
                Events.stepStart(1, "model_output"),
                Events.event(data),
                Events.stepDelta(1, "Hel"),
                Events.interactionCompleted(),
            ).collectOutcome()

            assertEquals(LKAIStreamOutcome(texts = emptyList(), end = "Malformed"), outcome, data)
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Map terminal events
    // spectra-scenario: kotlin-gemini-provider / Map terminal events / terminal events
    @Test
    fun stream_各種互動狀態_第一個結束事件決定結果() = runTest {
        // interaction（null 表示沒有這個鍵）與預期的結果
        val cases = listOf(
            """{"status":"completed"}""" to "Finished(COMPLETED)",
            """{"status":"completed","errors":"none"}""" to "Finished(COMPLETED)",
            """{"status":"incomplete"}""" to "Finished(MAX_OUTPUT_TOKENS)",
            """{"status":"failed","errors":[{"code":"safety","message":"Blocked."}]}""" to "Refused(detail=safety)",
            """{"status":"failed","model":5,"usage":"none","errors":[{"code":"api_error","message":"Internal error."}]}""" to
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """{"status":"failed"}""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """{"status":"failed","errors":null}""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """{"status":"failed","errors":[]}""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """{"status":"failed","errors":[{"code":500,"message":"Internal error."}]}""" to "Malformed",
            """{"status":"failed","errors":"none"}""" to "Malformed",
            """{"status":"completed","usage":{"total_input_tokens":"12","total_output_tokens":5}}""" to "Malformed",
            """{"status":"requires_action"}""" to "InvalidResponse(reason=Unexpected interaction status: requires_action)",
            """{"status":"cancelled"}""" to "InvalidResponse(reason=Unexpected interaction status: cancelled)",
            "{}" to "InvalidResponse(reason=The interaction completed without a status)",
            null to "Malformed",
        )

        for ((interaction, expected) in cases) {
            val outcome = client(
                Events.stepStart(0, "model_output"),
                Events.stepDelta(0, "Hel"),
                Events.interactionCompletedWith(interaction),
                Events.interactionCompleted(),
            ).collectOutcome()

            assertEquals(LKAIStreamOutcome(texts = listOf("Hel"), end = expected), outcome, "$interaction")
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Map terminal events
    @Test
    fun stream_狀態不是完成或達到上限_不讀model與usage() = runTest {
        val interaction = """{"status":"cancelled","model":5,"usage":"none","errors":"none"}"""

        val outcome = client(Events.interactionCompletedWith(interaction)).collectOutcome()

        assertEquals("InvalidResponse(reason=Unexpected interaction status: cancelled)", outcome.end)
    }

    // spectra-scenario: kotlin-gemini-provider / Finish at the output token limit while still thinking
    @Test
    fun invoke_還在思考就達到輸出上限_回傳空的文字與MAX_OUTPUT_TOKENS() = runTest {
        val response = client(
            Events.stepStart(0, "thought"),
            Events.thoughtSignatureDelta(0),
            Events.stepStop(0),
            Events.interactionCompleted(status = "incomplete"),
        ).invoke(validRequest)

        assertEquals("", response.text)
        assertEquals(LKAIFinishReason.MAX_OUTPUT_TOKENS, response.completion.finishReason)
    }

    // spectra-scenario: kotlin-gemini-provider / Report the model of the completed interaction
    // spectra-scenario: kotlin-gemini-provider / Report the model of the completed interaction / responding models
    @Test
    fun stream_結束事件的interaction有或沒有model_回應的模型是那個值或null() = runTest {
        val cases = listOf(
            """{"status":"completed","model":"gemini-3.6-flash"}""" to "gemini-3.6-flash",
            """{"status":"completed"}""" to null,
        )

        for ((interaction, expected) in cases) {
            val events = client(
                Events.interactionCreated(model = "gemini-3.5-flash"),
                Events.interactionCompletedWith(interaction),
            ).stream(validRequest).toList()

            assertEquals(listOf(Events.finished(LKAIFinishReason.COMPLETED, respondingModel = expected)), events, interaction)
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Map the usage of the completed interaction
    // spectra-scenario: kotlin-gemini-provider / Map the usage of the completed interaction / usage values
    @Test
    fun stream_各種用量_對應成結束事件的用量且輸出包含思考() = runTest {
        val cases = listOf(
            """{"total_input_tokens":41,"total_cached_tokens":0,"total_output_tokens":3,"total_thought_tokens":528,""" +
                """"total_tokens":572}""" to
                LKAIUsage(inputTokens = 41, outputTokens = 531, cachedInputTokens = 0, reasoningOutputTokens = 528),
            """{"total_input_tokens":5000,"total_cached_tokens":2033,"total_output_tokens":10,"total_thought_tokens":0,""" +
                """"total_tokens":5010}""" to
                LKAIUsage(inputTokens = 5000, outputTokens = 10, cachedInputTokens = 2033, reasoningOutputTokens = 0),
            """{"total_input_tokens":12,"total_output_tokens":5,"total_tokens":17}""" to
                LKAIUsage(inputTokens = 12, outputTokens = 5, cachedInputTokens = null, reasoningOutputTokens = null),
            "null" to null,
            """{"total_output_tokens":5}""" to null,
            """{"total_input_tokens":12}""" to null,
        )

        for ((usage, expected) in cases) {
            val events = client(Events.interactionCompleted(usage = usage)).stream(validRequest).toList()

            assertEquals(listOf(Events.finished(LKAIFinishReason.COMPLETED, usage = expected)), events, usage)
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Map the usage of the completed interaction
    @Test
    fun stream_達到輸出上限_結束事件一樣帶用量與回應的模型() = runTest {
        val usage = """{"total_input_tokens":12,"total_output_tokens":0,"total_thought_tokens":64}"""

        val events = client(Events.interactionCompleted(status = "incomplete", usage = usage)).stream(validRequest).toList()

        val expected = LKAIUsage(inputTokens = 12, outputTokens = 64, cachedInputTokens = null, reasoningOutputTokens = 64)
        assertEquals(listOf(Events.finished(LKAIFinishReason.MAX_OUTPUT_TOKENS, usage = expected)), events)
    }

    private val helloEvents = listOf(
        LKAIChatStreamEvent.TextDelta("Hel"),
        LKAIChatStreamEvent.TextDelta("lo"),
        Events.finished(LKAIFinishReason.COMPLETED),
    )

    /** 以一次回應 [events] 的 engine 建立的 client。 */
    private fun client(vararg events: LKAIServerSentEvent): LKGeminiClient =
        LKGeminiClient(apiKey = "test-key", engine = LKAIRecordingEngine { respondEvents(events.toList()) }.engine)
}
