package io.github.leoho0722.lkaikit

import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import io.github.leoho0722.lkaikit.anthropic.LKAnthropicTestEvents
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class LKAIChatRequestValidationTest {

    private val userMessage = LKAIMessage(role = LKAIMessageRole.USER, text = "Hi")

    // spectra-scenario: kotlin-chat-client / Reject an invalid request before sending it
    // spectra-scenario: kotlin-chat-client / Reject an invalid request before sending it / validation rules
    @Test
    fun stream_違反規則的請求_丟出InvalidRequest且不送出請求() = runTest {
        val cases = listOf(
            LKAIChatRequest(model = "", messages = listOf(userMessage), maxOutputTokens = 16) to "model must not be empty",
            LKAIChatRequest(model = "claude-haiku-5-5", messages = emptyList(), maxOutputTokens = 16) to
                "messages must not be empty",
            LKAIChatRequest(model = "claude-haiku-5-5", messages = listOf(userMessage), maxOutputTokens = 0) to
                "maxOutputTokens must be at least 1",
            LKAIChatRequest(model = "", messages = emptyList(), maxOutputTokens = 0) to "model must not be empty",
        )

        for ((request, expected) in cases) {
            val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }
            val client = LKAnthropicClient(apiKey = "test-key", engine = recording.engine)

            val error = assertFailsWith<LKAIException.InvalidRequest> { client.stream(request).collect() }

            assertEquals(expected, error.developerMessage, request.toString())
            assertEquals(0, recording.requests.size, request.toString())
        }
    }

    // spectra-scenario: kotlin-chat-client / Accept a model name of whitespace
    @Test
    fun stream_只有空白的模型_送出請求() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }
        val request = LKAIChatRequest(model = " ", messages = listOf(userMessage), maxOutputTokens = 16)

        LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(request).collect()

        assertEquals(1, recording.requests.size)
        assertEquals(" ", recording.requests.single().bodyJson.jsonObject.getValue("model").jsonPrimitive.content)
    }
}
