package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIEffort
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIRecordingEngine
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIStreamOutcome
import io.github.leoho0722.lkaikit.collectOutcome
import io.github.leoho0722.lkaikit.respondEvents
import io.github.leoho0722.lkaikit.respondStatus
import io.github.leoho0722.lkaikit.validRequest
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import io.github.leoho0722.lkaikit.gemini.LKGeminiTestEvents as Events

class LKGeminiClientErrorTest {

    /** 範例表的一列：狀態碼、整個錯誤內容、預期的錯誤與 `retry-after` 標頭（`null` 表示沒有）。 */
    private class ErrorResponseCase(val status: Int, val body: String, val expected: String, val retryAfter: String? = null)

    // spectra-scenario: kotlin-gemini-provider / Classify HTTP error responses
    // spectra-scenario: kotlin-gemini-provider / Classify HTTP error responses / error responses
    @Test
    fun stream_Interactions格式的HTTP錯誤_依code與狀態碼分類為範例表的錯誤() = runTest {
        assertClassified(
            ErrorResponseCase(
                400,
                """{"error":{"message":"Input blocked: prohibited content.","code":"prohibited_content"}}""",
                "Refused(detail=prohibited_content)",
            ),
            ErrorResponseCase(
                400,
                """{"error":{"message":"The response was blocked.","code":"safety"}}""",
                "Refused(detail=safety)",
            ),
            ErrorResponseCase(
                402,
                """{"error":{"message":"Your Prepay credit balance is depleted.","code":"payment_required"}}""",
                "QuotaExceeded",
            ),
            ErrorResponseCase(
                429,
                """{"error":{"message":"You have exceeded your daily quota.","code":"quota_exceeded"}}""",
                "QuotaExceeded",
                retryAfter = "20",
            ),
            ErrorResponseCase(
                429,
                """{"error":{"message":"Rate limit exceeded. Please retry in 27s.","code":"too_many_requests"}}""",
                "RateLimited(retryAfter=27s)",
                retryAfter = "27",
            ),
            ErrorResponseCase(
                429,
                """{"error":{"message":"Rate limit exceeded.","code":"rate_limit_exceeded"}}""",
                "RateLimited(retryAfter=null)",
            ),
            ErrorResponseCase(
                400,
                """{"error":{"message":"max_output_tokens greater than 1048576 is not supported.","code":"invalid_request"}}""",
                "InvalidRequest(developerMessage=max_output_tokens greater than 1048576 is not supported.)",
            ),
            ErrorResponseCase(
                404,
                """{"error":{"message":"Model 'gemini-0' not found.","code":"not_found"}}""",
                "InvalidRequest(developerMessage=Model 'gemini-0' not found.)",
            ),
            ErrorResponseCase(
                409,
                """{"error":{"message":"The request conflicts with another request.","code":"conflict"}}""",
                "InvalidRequest(developerMessage=The request conflicts with another request.)",
            ),
            ErrorResponseCase(400, """{"error":{"code":"invalid_request"}}""", "InvalidRequest(developerMessage=null)"),
            ErrorResponseCase(
                503,
                """{"error":{"message":"This model is currently experiencing high demand.","code":"service_unavailable"}}""",
                "ServiceUnavailable(statusCode=503, retryAfter=5s)",
                retryAfter = "5",
            ),
            ErrorResponseCase(
                500,
                """{"error":{"message":"An internal error has occurred.","code":"api_error"}}""",
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
            ),
        )
    }

    // spectra-scenario: kotlin-gemini-provider / Classify HTTP error responses
    // spectra-scenario: kotlin-gemini-provider / Classify HTTP error responses / error responses
    @Test
    fun stream_Google通用格式或無法辨識的HTTP錯誤_依金鑰是否無效與狀態碼失敗() = runTest {
        val errorInfo = """"@type":"type.googleapis.com/google.rpc.ErrorInfo""""
        assertClassified(
            ErrorResponseCase(
                400,
                """[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.",""" +
                    """"status":"INVALID_ARGUMENT","details":[{$errorInfo,"reason":"API_KEY_INVALID","domain":"googleapis.com"}]}}]""",
                "InvalidApiKey",
            ),
            ErrorResponseCase(
                400,
                """{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.",""" +
                    """"status":"INVALID_ARGUMENT","details":[""" +
                    """{"@type":"type.googleapis.com/google.rpc.LocalizedMessage","locale":"en-US"},""" +
                    """{$errorInfo,"reason":"API_KEY_INVALID"}]}}""",
                "InvalidApiKey",
            ),
            ErrorResponseCase(
                401,
                """[{"error":{"code":401,"message":"API key not valid. Please pass a valid API key.",""" +
                    """"status":"UNAUTHENTICATED","details":[{$errorInfo,"reason":"ACCESS_TOKEN_TYPE_UNSUPPORTED"}]}}]""",
                "InvalidApiKey",
            ),
            ErrorResponseCase(
                403,
                """[{"error":{"code":403,"message":"Permission denied on the service.","status":"PERMISSION_DENIED",""" +
                    """"details":[{$errorInfo,"reason":"ACCESS_DENIED"}]}}]""",
                "PermissionDenied",
            ),
            ErrorResponseCase(
                400,
                """[{"error":{"code":400,"message":"Request contains an invalid argument.","status":"INVALID_ARGUMENT"}}]""",
                "InvalidRequest(developerMessage=Request contains an invalid argument.)",
            ),
            ErrorResponseCase(
                400,
                """[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.",""" +
                    """"status":"INVALID_ARGUMENT"}}]""",
                "InvalidRequest(developerMessage=API key not valid. Please pass a valid API key.)",
            ),
            ErrorResponseCase(
                400,
                """{"error":{"code":400,"message":"User location is not supported for the API use.",""" +
                    """"status":"FAILED_PRECONDITION"}}""",
                "InvalidRequest(developerMessage=User location is not supported for the API use.)",
            ),
            ErrorResponseCase(
                400,
                """[{"error":{"code":400,"status":"INVALID_ARGUMENT"}}]""",
                "InvalidRequest(developerMessage=null)",
            ),
            ErrorResponseCase(
                400,
                """[{"error":{"code":400,"message":5,"status":"INVALID_ARGUMENT"}}]""",
                "InvalidRequest(developerMessage=null)",
            ),
            ErrorResponseCase(
                400,
                """[{"error":{"code":400,"message":5,"details":["x",{"reason":5},{"reason":"API_KEY_INVALID"}]}}]""",
                "InvalidApiKey",
            ),
            ErrorResponseCase(
                400,
                """[{"error":{"code":"invalid_request","details":[{"reason":"API_KEY_INVALID"}]}}]""",
                "InvalidRequest(developerMessage=null)",
            ),
            ErrorResponseCase(
                400,
                """{"error":{"code":400,"message":"Bad request.","details":"API_KEY_INVALID"}}""",
                "InvalidRequest(developerMessage=Bad request.)",
            ),
            ErrorResponseCase(400, "[]", "InvalidRequest(developerMessage=null)"),
            ErrorResponseCase(502, "not json", "ServiceUnavailable(statusCode=502, retryAfter=null)"),
        )
    }

    // spectra-scenario: kotlin-gemini-provider / Report an effort level the API rejects
    @Test
    fun stream_服務不接受effort_丟出帶服務訊息的InvalidRequest() = runTest {
        val message = "The value 'none' is not supported for 'generation_config.thinking_level'."
        val recording = LKAIRecordingEngine {
            respondStatus(400, body = """{"error":{"message":"$message","code":"invalid_request"}}""")
        }
        val request = LKAIChatRequest(
            model = "gemini-3.5-flash-lite",
            messages = validRequest.messages,
            maxOutputTokens = 1024,
            effort = LKAIEffort.NO_REASONING,
        )

        val error = assertFailsWith<LKAIException.InvalidRequest> {
            LKGeminiClient(apiKey = "test-key", engine = recording.engine).stream(request).collect()
        }

        assertEquals(message, error.developerMessage)
    }

    // spectra-scenario: kotlin-gemini-provider / Error event in the middle of a stream
    // spectra-scenario: kotlin-gemini-provider / Error event in the middle of a stream / error events
    @Test
    fun stream_交出文字後收到error事件_先交出文字再依code失敗() = runTest {
        // error 物件（null 表示沒有這個鍵）與預期的錯誤
        val cases = listOf(
            """{"code":"safety","message":"Blocked."}""" to "Refused(detail=safety)",
            """{"code":"recitation","message":"Blocked."}""" to "Refused(detail=recitation)",
            """{"code":"rate_limit_exceeded","message":"Rate limit exceeded."}""" to "RateLimited(retryAfter=null)",
            """{"code":"too_many_requests","message":"Too many requests."}""" to "RateLimited(retryAfter=null)",
            """{"code":"quota_exceeded","message":"Daily quota exceeded."}""" to "QuotaExceeded",
            """{"code":"api_error","message":"Internal error."}""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """{"code":"bad_gateway","message":"Bad gateway."}""" to "ServiceUnavailable(statusCode=502, retryAfter=null)",
            """{"code":"service_unavailable","message":"High demand."}""" to
                "ServiceUnavailable(statusCode=503, retryAfter=null)",
            """{"code":"gateway_timeout","message":"Deadline expired before operation could complete."}""" to
                "ServiceUnavailable(statusCode=504, retryAfter=null)",
            """{"code":"deadline_exceeded","message":"Deadline exceeded."}""" to
                "ServiceUnavailable(statusCode=504, retryAfter=null)",
            """{"code":"authentication","message":"API key not valid."}""" to "InvalidApiKey",
            """{"code":"permission_denied","message":"Permission denied."}""" to "PermissionDenied",
            """{"code":"invalid_request","message":"Invalid request."}""" to "InvalidRequest(developerMessage=Invalid request.)",
            """{"code":"new_unknown_code","message":"Something went wrong."}""" to
                "InvalidResponse(reason=Unrecognized stream error code new_unknown_code: Something went wrong.)",
            """{"code":null,"message":"Something went wrong."}""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            "{}" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            null to "Malformed",
            """{"code":500,"message":"Something went wrong."}""" to "Malformed",
        )

        for ((error, expected) in cases) {
            val outcome = outcomeAfterText(Events.error(error), Events.interactionCompleted())

            assertEquals(LKAIStreamOutcome(texts = listOf("Hel"), end = expected), outcome, "$error")
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Error event in the middle of a stream
    @Test
    fun stream_error事件的code是每個被擋下的代碼或payment_required_對應成Refused或QuotaExceeded() = runTest {
        val blockedCodes = listOf(
            "safety", "jailbreak", "prohibited_content", "blocklist", "recitation", "language", "spii", "content_blocked",
            "image_safety", "image_prohibited_content", "image_recitation", "image_other",
        )

        for (code in blockedCodes) {
            assertEquals("Refused(detail=$code)", outcomeAfterText(Events.error("""{"code":"$code"}""")).end)
        }
        assertEquals("QuotaExceeded", outcomeAfterText(Events.error("""{"code":"payment_required"}""")).end)
    }

    /** 確認每一列的錯誤回應都分類成預期的錯誤。 */
    private suspend fun assertClassified(vararg cases: ErrorResponseCase) {
        for (case in cases) {
            val headers = case.retryAfter?.let { mapOf("retry-after" to it) } ?: emptyMap()
            val recording = LKAIRecordingEngine { respondStatus(case.status, body = case.body, headers = headers) }

            val outcome = LKGeminiClient(apiKey = "test-key", engine = recording.engine).collectOutcome()

            assertEquals(case.expected, outcome.end, "狀態碼 ${case.status}，內容 ${case.body}")
        }
    }

    /** 收集先交出 `Hel`、再送出 [events] 的串流。 */
    private suspend fun outcomeAfterText(vararg events: LKAIServerSentEvent): LKAIStreamOutcome {
        val text = listOf(Events.stepStart(0, "model_output"), Events.stepDelta(0, "Hel"))
        val recording = LKAIRecordingEngine { respondEvents(text + events) }
        return LKGeminiClient(apiKey = "test-key", engine = recording.engine).collectOutcome()
    }
}
