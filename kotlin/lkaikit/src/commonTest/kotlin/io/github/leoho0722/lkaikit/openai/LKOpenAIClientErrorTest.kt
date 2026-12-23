package io.github.leoho0722.lkaikit.openai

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
import io.github.leoho0722.lkaikit.openai.LKOpenAITestEvents as Events

class LKOpenAIClientErrorTest {

    /** 範例表的一列：狀態碼、整個錯誤內容、`retry-after` 標頭（`null` 表示沒有）與預期的錯誤。 */
    private class ErrorResponseCase(val status: Int, val body: String, val retryAfter: String?, val expected: String)

    // spectra-scenario: kotlin-openai-provider / Classify HTTP error responses
    // spectra-scenario: kotlin-openai-provider / Classify HTTP error responses / error responses
    @Test
    fun stream_HTTP錯誤回應_依code與type與狀態碼分類為範例表的錯誤() = runTest {
        val cases = listOf(
            case(
                401,
                """{"message":"Incorrect API key provided.","type":"invalid_request_error","code":"invalid_api_key"}""",
                "InvalidApiKey",
            ),
            case(402, """{"message":"Payment required.","type":"invalid_request_error","code":null}""", "QuotaExceeded"),
            case(
                403,
                """{"message":"Country, region, or territory not supported","type":"request_forbidden",""" +
                    """"code":"unsupported_country_region_territory"}""",
                "PermissionDenied",
            ),
            case(
                403,
                """{"message":"This request was stopped by misalignment monitoring.","type":"invalid_request_error",""" +
                    """"code":"misalignment_policy_violation"}""",
                "Refused(detail=misalignment_policy_violation)",
            ),
            case(
                400,
                """{"message":"This request was flagged as potentially suspicious.","type":"invalid_request_error",""" +
                    """"code":"cyber_policy"}""",
                "Refused(detail=cyber_policy)",
            ),
            case(
                429,
                """{"message":"Rate limit reached for requests","type":"requests","code":"rate_limit_exceeded"}""",
                "RateLimited(retryAfter=20s)",
                retryAfter = "20",
            ),
            case(
                429,
                """{"message":"Please slow down.","type":"rate_limit_error","code":"slow_down"}""",
                "RateLimited(retryAfter=null)",
            ),
            case(
                429,
                """{"message":"You exceeded your current quota.","type":"insufficient_quota","code":"insufficient_quota"}""",
                "QuotaExceeded",
            ),
            case(
                429,
                """{"message":"Your credit balance is exhausted.","type":"requests","code":"credit_balance_exhausted"}""",
                "QuotaExceeded",
                retryAfter = "20",
            ),
            case(
                429,
                """{"message":"Organization spend limit exceeded.","type":"requests","code":"organization_spend_limit_exceeded"}""",
                "QuotaExceeded",
            ),
            case(
                429,
                """{"message":"Project spend limit exceeded.","type":"requests","code":"project_spend_limit_exceeded"}""",
                "QuotaExceeded",
            ),
            case(
                429,
                """{"message":"API key spend limit exceeded.","type":"requests","code":"api_key_spend_limit_exceeded"}""",
                "QuotaExceeded",
            ),
            case(
                429,
                """{"message":"Organization usage limit exceeded.","type":"requests","code":"organization_usage_limit_exceeded"}""",
                "QuotaExceeded",
            ),
            case(
                429,
                """{"message":"Billing hard limit reached.","type":"requests","code":"billing_hard_limit_reached"}""",
                "QuotaExceeded",
            ),
            case(429, """{"message":"Quota exhausted.","type":"insufficient_quota","code":null}""", "QuotaExceeded"),
            case(429, """{"type":"insufficient_quota","code":"insufficient_quota"}""", "QuotaExceeded"),
            case(
                400,
                """{"message":"Your input exceeds the context window of this model.","type":"invalid_request_error","code":null}""",
                "InvalidRequest(developerMessage=Your input exceeds the context window of this model.)",
            ),
            case(
                404,
                """{"message":"The model 'gpt-0' does not exist.","type":"invalid_request_error","code":"model_not_found"}""",
                "InvalidRequest(developerMessage=The model 'gpt-0' does not exist.)",
            ),
            case(
                422,
                """{"message":"Unprocessable input.","type":"invalid_request_error","code":null}""",
                "InvalidRequest(developerMessage=Unprocessable input.)",
            ),
            case(400, "{}", "InvalidRequest(developerMessage=null)"),
            case(
                400,
                """{"message":"Bad request","type":"invalid_request_error","code":400}""",
                "InvalidRequest(developerMessage=null)",
            ),
            case(
                503,
                """{"message":"Model temporarily overloaded","type":"service_unavailable_error","code":"server_is_overloaded"}""",
                "ServiceUnavailable(statusCode=503, retryAfter=5s)",
                retryAfter = "5",
            ),
            case(
                500,
                """{"message":"The server had an error while processing your request.","type":"server_error","code":null}""",
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
            ),
            ErrorResponseCase(502, "not json", null, "ServiceUnavailable(statusCode=502, retryAfter=null)"),
        )

        for (case in cases) {
            val headers = case.retryAfter?.let { mapOf("retry-after" to it) } ?: emptyMap()
            val recording = LKAIRecordingEngine { respondStatus(case.status, body = case.body, headers = headers) }

            val outcome = LKOpenAIClient(apiKey = "test-key", engine = recording.engine).collectOutcome()

            assertEquals(case.expected, outcome.end, "狀態碼 ${case.status}，內容 ${case.body}")
        }
    }

    // spectra-scenario: kotlin-openai-provider / Report an effort level the API rejects
    @Test
    fun stream_模型不接受effort_丟出帶服務訊息的InvalidRequest() = runTest {
        val message = "Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model."
        val body = """{"error":{"code":"unsupported_value","message":"$message","param":"reasoning.effort",""" +
            """"type":"invalid_request_error"}}"""
        val recording = LKAIRecordingEngine { respondStatus(400, body = body) }
        val request = LKAIChatRequest(
            model = "gpt-6-luna",
            messages = validRequest.messages,
            maxOutputTokens = 1024,
            effort = LKAIEffort.MINIMAL,
        )

        val error = assertFailsWith<LKAIException.InvalidRequest> {
            LKOpenAIClient(apiKey = "test-key", engine = recording.engine).stream(request).collect()
        }

        assertEquals(message, error.developerMessage)
    }

    // spectra-scenario: kotlin-openai-provider / Error event in the middle of a stream
    // spectra-scenario: kotlin-openai-provider / Error event in the middle of a stream / error events
    @Test
    fun stream_交出文字後收到error事件_先交出文字再依code失敗() = runTest {
        // error 事件最外層的 code 與 message 兩個欄位，以及預期的錯誤
        val cases = listOf(
            """"code":"rate_limit_exceeded","message":"Rate limit reached."""" to "RateLimited(retryAfter=null)",
            """"code":"slow_down","message":"Please slow down."""" to "RateLimited(retryAfter=null)",
            """"code":"insufficient_quota","message":"You exceeded your current quota."""" to "QuotaExceeded",
            """"code":"api_key_spend_limit_exceeded","message":"API key spend limit exceeded."""" to "QuotaExceeded",
            """"code":"server_is_overloaded","message":"Model temporarily overloaded"""" to
                "ServiceUnavailable(statusCode=503, retryAfter=null)",
            """"code":"server_error","message":"The model failed to generate a response."""" to
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """"code":"vector_store_timeout","message":"Vector store timed out."""" to
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """"code":"cyber_policy","message":"Request flagged."""" to "Refused(detail=cyber_policy)",
            """"code":"bio_policy","message":"Request blocked."""" to "Refused(detail=bio_policy)",
            """"code":"misalignment_policy_violation","message":"Request stopped."""" to
                "Refused(detail=misalignment_policy_violation)",
            """"code":"invalid_prompt","message":"Invalid prompt."""" to "InvalidRequest(developerMessage=Invalid prompt.)",
            """"code":"data_residency_mismatch","message":"Data residency mismatch."""" to
                "InvalidRequest(developerMessage=Data residency mismatch.)",
            """"code":"new_unknown_code","message":"Something went wrong."""" to
                "InvalidResponse(reason=Unrecognized stream error code new_unknown_code: Something went wrong.)",
            """"code":null,"message":"Something went wrong."""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """"param":null""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """"code":500,"message":"Something went wrong."""" to "Malformed",
        )

        for ((fields, expected) in cases) {
            val outcome = outcomeAfterText(Events.event("""{"type":"error",$fields,"sequence_number":1}"""), Events.responseCompleted())

            assertEquals(LKAIStreamOutcome(texts = listOf("Hel"), end = expected), outcome, fields)
        }
    }

    // spectra-scenario: kotlin-openai-provider / Error event with a nested error object
    // spectra-scenario: kotlin-openai-provider / Error event with a nested error object / nested error events
    @Test
    fun stream_error事件的內容在巢狀的error物件_依它的code與type失敗() = runTest {
        val cases = listOf(
            """{"type":"error","error":{"type":"insufficient_quota","code":"credit_balance_exhausted",""" +
                """"message":"You have no credits remaining.","param":null}}""" to "QuotaExceeded",
            """{"type":"error","error":{"type":"insufficient_quota","code":null,"message":"You exceeded your current quota."}}""" to
                "QuotaExceeded",
            """{"type":"error","error":{"type":"invalid_request_error","code":"cyber_policy","message":"Request flagged."}}""" to
                "Refused(detail=cyber_policy)",
            """{"type":"error","error":{"type":"insufficient_quota","code":"bio_policy","message":"Request blocked."}}""" to
                "Refused(detail=bio_policy)",
            """{"type":"error","error":{"type":"server_error","code":null,"message":"Sorry, something went wrong.","param":null}}""" to
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """{"type":"error","error":{"type":"new_type","code":"new_unknown_code","message":"Something went wrong."}}""" to
                "InvalidResponse(reason=Unrecognized stream error code new_unknown_code: Something went wrong.)",
            """{"type":"error","error":{"type":"invalid_request_error","code":"context_length_exceeded",""" +
                """"message":"Your input exceeds the context window of this model."}}""" to
                "InvalidRequest(developerMessage=Your input exceeds the context window of this model.)",
            """{"type":"error","error":{"type":"invalid_request_error","code":null,""" +
                """"message":"Your input exceeds the context window of this model."}}""" to
                "InvalidRequest(developerMessage=Your input exceeds the context window of this model.)",
            """{"type":"error","error":{"type":"invalid_request_error","code":"new_unknown_code",""" +
                """"message":"Something went wrong."}}""" to
                "InvalidResponse(reason=Unrecognized stream error code new_unknown_code: Something went wrong.)",
            """{"type":"error","error":{}}""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """{"type":"error","code":5,"message":5,"error":{"code":"server_is_overloaded"}}""" to
                "ServiceUnavailable(statusCode=503, retryAfter=null)",
            """{"type":"error","error":null,"code":"insufficient_quota","message":"You exceeded your current quota."}""" to
                "QuotaExceeded",
            """{"type":"error","error":"server_error"}""" to "Malformed",
            """{"type":"error","error":{"type":5,"code":"server_error"}}""" to "Malformed",
            """{"type":"error","error":{"type":"server_error","code":500}}""" to "Malformed",
        )

        for ((data, expected) in cases) {
            val outcome = outcomeAfterText(Events.event(data))

            assertEquals(LKAIStreamOutcome(texts = listOf("Hel"), end = expected), outcome, data)
        }
    }

    // spectra-scenario: kotlin-openai-provider / Failed response in the middle of a stream
    // spectra-scenario: kotlin-openai-provider / Failed response in the middle of a stream / failed responses
    @Test
    fun stream_交出文字後收到responseFailed_先交出文字再依error的code與type失敗() = runTest {
        // response.error（null 表示沒有這個鍵）與預期的錯誤
        val cases = listOf(
            """{"code":"rate_limit_exceeded","message":"Rate limit reached."}""" to "RateLimited(retryAfter=null)",
            """{"code":"server_error","message":"The model failed to generate a response."}""" to
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """{"code":"bio_policy","message":"Request blocked."}""" to "Refused(detail=bio_policy)",
            """{"code":"invalid_prompt","message":"Invalid prompt."}""" to "InvalidRequest(developerMessage=Invalid prompt.)",
            """{"code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}""" to
                "InvalidRequest(developerMessage=Your input exceeds the context window of this model.)",
            """{"type":"insufficient_quota","code":null,"message":"You exceeded your current quota."}""" to "QuotaExceeded",
            """{"type":"insufficient_quota","code":"bio_policy","message":"Request blocked."}""" to "Refused(detail=bio_policy)",
            """{"type":5,"code":"server_error","message":"Failed."}""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            """{"type":"invalid_request_error","message":"Invalid request."}""" to
                "InvalidRequest(developerMessage=Invalid request.)",
            """{"code":"new_unknown_code"}""" to
                "InvalidResponse(reason=Unrecognized stream error code new_unknown_code: no message)",
            null to "ServiceUnavailable(statusCode=500, retryAfter=null)",
        )

        for ((error, expected) in cases) {
            val outcome = outcomeAfterText(Events.responseFailed(error))

            assertEquals(LKAIStreamOutcome(texts = listOf("Hel"), end = expected), outcome, "$error")
        }
    }

    /** 範例表中寫 `error` 物件的一列，[error] 是那個物件的 JSON。 */
    private fun case(status: Int, error: String, expected: String, retryAfter: String? = null): ErrorResponseCase =
        ErrorResponseCase(status, """{"error":$error}""", retryAfter, expected)

    /** 收集先交出 `Hel`、再送出 [events] 的串流。 */
    private suspend fun outcomeAfterText(vararg events: LKAIServerSentEvent): LKAIStreamOutcome {
        val recording = LKAIRecordingEngine { respondEvents(listOf(Events.outputTextDelta("Hel")) + events) }
        return LKOpenAIClient(apiKey = "test-key", engine = recording.engine).collectOutcome()
    }
}
