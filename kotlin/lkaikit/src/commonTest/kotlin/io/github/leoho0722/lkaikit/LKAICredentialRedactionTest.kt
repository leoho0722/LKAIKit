package io.github.leoho0722.lkaikit

import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import io.github.leoho0722.lkaikit.gemini.LKGeminiClient
import io.github.leoho0722.lkaikit.openai.LKOpenAIClient
import io.ktor.client.engine.mock.MockRequestHandleScope
import io.ktor.client.request.HttpResponseData
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

class LKAICredentialRedactionTest {

    // spectra-scenario: kotlin-chat-client / Redact the API key in the text of an error
    // spectra-scenario: kotlin-chat-client / Redact the API key in the text of an error / redacted errors
    @Test
    fun stream_服務的錯誤文字含金鑰_遮蔽錯誤而不改回答() = runTest {
        val answer = "Key test-secret-123"
        // 金鑰、服務回報錯誤的事件與預期的錯誤
        val cases = listOf(
            Triple(
                "test-secret-123",
                LKAIFakeEvents.invalidRequest("Header test-secret-123 is malformed: test-secret-123"),
                "InvalidRequest(developerMessage=Header [REDACTED] is malformed: [REDACTED])",
            ),
            Triple("test-secret-123", LKAIFakeEvents.refusal("test-secret-123"), "Refused(detail=[REDACTED])"),
            Triple(
                "test-secret-123",
                LKAIFakeEvents.error(code = "new_code", message = "test-secret-123"),
                "InvalidResponse(reason=Unrecognized stream error code new_code: [REDACTED])",
            ),
            Triple(
                "test-secret-123",
                LKAIFakeEvents.invalidRequest("max_tokens: too large"),
                "InvalidRequest(developerMessage=max_tokens: too large)",
            ),
            Triple("test-secret-123", LKAIFakeEvents.invalidRequest(null), "InvalidRequest(developerMessage=null)"),
            Triple(
                "test-secret-123",
                LKAIFakeEvents.error(code = null, message = null),
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
            ),
            Triple("", LKAIFakeEvents.invalidRequest("Bad request."), "InvalidRequest(developerMessage=Bad request.)"),
        )

        for ((apiKey, failure, expected) in cases) {
            val recording = LKAIRecordingEngine { respondEvents(listOf(LKAIFakeEvents.text(answer), failure)) }

            val outcome = LKAIFakeChatClient(recording.engine, apiKey).collectOutcome()

            assertEquals(LKAIStreamOutcome(texts = listOf(answer), end = expected), outcome, "$apiKey / ${failure.data}")
        }
    }

    // spectra-scenario: kotlin-chat-client / Keep the error of the request check when the API key is blank
    @Test
    fun stream_金鑰只有空白且請求沒有訊息_錯誤說明不變() = runTest {
        // 請求的檢查比金鑰的檢查早，所以這種金鑰也會走到遮蔽
        val client = LKAnthropicClient(apiKey = " ", engine = engine { respondEvents(emptyList()) })
        val request = LKAIChatRequest(model = "test-model", messages = emptyList(), maxOutputTokens = 16)

        val outcome = client.collectOutcome(request)

        assertEquals("InvalidRequest(developerMessage=messages must not be empty)", outcome.end)
    }

    // spectra-scenario: kotlin-chat-client / Every provider client redacts its own API key
    // spectra-scenario: kotlin-chat-client / Every provider client redacts its own API key / provider clients
    @Test
    fun stream_各供應商的服務回顯金鑰_丟出的錯誤遮蔽金鑰() = runTest {
        val apiKey = "test-secret-123"

        val anthropic = LKAnthropicClient(
            apiKey = apiKey,
            engine = engine {
                respondStatus(
                    400,
                    """{"type":"error","error":{"type":"invalid_request_error","message":"Header test-secret-123 is malformed."}}""",
                )
            },
        )
        assertEquals("InvalidRequest(developerMessage=Header [REDACTED] is malformed.)", anthropic.collectOutcome().end)

        val openAI = LKOpenAIClient(
            apiKey = apiKey,
            engine = engine {
                val data = """{"type":"error","error":{"type":"new_type","code":"new_code",""" +
                    """"message":"Key test-secret-123 was rejected."}}"""
                respondEvents(listOf(LKAIServerSentEvent(event = "error", data = data)))
            },
        )
        assertEquals(
            "InvalidResponse(reason=Unrecognized stream error code new_code: Key [REDACTED] was rejected.)",
            openAI.collectOutcome().end,
        )

        val gemini = LKGeminiClient(
            apiKey = apiKey,
            engine = engine {
                respondStatus(
                    400,
                    """{"error":{"code":400,"message":"Key test-secret-123 is malformed.","status":"INVALID_ARGUMENT"}}""",
                )
            },
        )
        assertEquals("InvalidRequest(developerMessage=Key [REDACTED] is malformed.)", gemini.collectOutcome().end)
    }

    private fun engine(respond: MockRequestHandleScope.() -> HttpResponseData) = LKAIRecordingEngine { respond() }.engine
}
