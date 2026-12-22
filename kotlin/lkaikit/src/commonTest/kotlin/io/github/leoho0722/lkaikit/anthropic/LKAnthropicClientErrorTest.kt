package io.github.leoho0722.lkaikit.anthropic

import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIRecordingEngine
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.describe
import io.github.leoho0722.lkaikit.respondEvents
import io.github.leoho0722.lkaikit.respondStatus
import io.github.leoho0722.lkaikit.validRequest
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

class LKAnthropicClientErrorTest {

    /** 範例表的一列：狀態碼、錯誤內容、`retry-after` 標頭（`null` 表示沒有）與預期的錯誤。 */
    private class ErrorResponseCase(val status: Int, val body: String, val retryAfter: String?, val expected: String)

    // spectra-scenario: kotlin-anthropic-provider / Classify HTTP error responses
    // spectra-scenario: kotlin-anthropic-provider / Classify HTTP error responses / error responses
    @Test
    fun stream_HTTP錯誤回應_依error類型分類為範例表的錯誤() = runTest {
        val cases = listOf(
            ErrorResponseCase(401, errorBody("""{"type":"authentication_error","message":"invalid x-api-key"}"""), null, "InvalidApiKey"),
            ErrorResponseCase(403, errorBody("""{"type":"permission_error","message":"Forbidden"}"""), null, "PermissionDenied"),
            ErrorResponseCase(402, errorBody("""{"type":"billing_error","message":"Billing problem"}"""), null, "QuotaExceeded"),
            ErrorResponseCase(
                429,
                errorBody("""{"type":"rate_limit_error","message":"Too many requests"}"""),
                "20",
                "RateLimited(retryAfter=20s)",
            ),
            ErrorResponseCase(
                429,
                """{"type":"error","error":{"type":"rate_limit_error","message":"You have reached your API usage limits.",""" +
                    """"details":{"error_code":"enforced_spend_limit_reached"}},"request_id":"req_1"}""",
                null,
                "QuotaExceeded",
            ),
            ErrorResponseCase(
                400,
                errorBody("""{"type":"invalid_request_error","message":"max_tokens: too large"}"""),
                null,
                "InvalidRequest(developerMessage=max_tokens: too large)",
            ),
            ErrorResponseCase(
                400,
                errorBody(
                    """{"type":"invalid_request_error","message":"You have reached your specified API usage limits. """ +
                        """You will regain access on 2026-12-01 at 00:00 UTC."}""",
                ),
                null,
                "QuotaExceeded",
            ),
            ErrorResponseCase(
                529,
                errorBody("""{"type":"overloaded_error","message":"Overloaded"}"""),
                "10",
                "ServiceUnavailable(statusCode=529, retryAfter=10s)",
            ),
            ErrorResponseCase(
                500,
                errorBody("""{"type":"api_error","message":"Internal server error"}"""),
                null,
                "ServiceUnavailable(statusCode=500, retryAfter=null)",
            ),
            ErrorResponseCase(
                504,
                errorBody("""{"type":"timeout_error","message":"Request timed out"}"""),
                "7",
                "ServiceUnavailable(statusCode=504, retryAfter=7s)",
            ),
            ErrorResponseCase(
                409,
                errorBody("""{"type":"conflict_error","message":"Conflict"}"""),
                null,
                "InvalidRequest(developerMessage=null)",
            ),
            ErrorResponseCase(502, "not json", null, "ServiceUnavailable(statusCode=502, retryAfter=null)"),
            ErrorResponseCase(400, errorBody("""{"message":"Bad request"}"""), null, "InvalidRequest(developerMessage=null)"),
        )

        for (case in cases) {
            val headers = case.retryAfter?.let { mapOf("retry-after" to it) } ?: emptyMap()
            val recording = LKAIRecordingEngine { respondStatus(case.status, body = case.body, headers = headers) }

            val error = assertFailsWith<LKAIException> {
                LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect()
            }

            assertEquals(case.expected, error.describe(), "狀態碼 ${case.status}，內容 ${case.body}")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Error event in the middle of a stream
    // spectra-scenario: kotlin-anthropic-provider / Error event in the middle of a stream / error events
    @Test
    fun stream_交出文字後收到error事件_先交出文字再依error類型失敗() = runTest {
        // error 事件的 data 與預期的錯誤；串流中沒有狀態碼與標頭，以 error 類型決定狀態碼、不帶等待時間
        val cases = listOf(
            errorBody("""{"type":"overloaded_error","message":"Overloaded"}""") to "ServiceUnavailable(statusCode=529, retryAfter=null)",
            errorBody("""{"type":"api_error","message":"Internal server error"}""") to "ServiceUnavailable(statusCode=500, retryAfter=null)",
            errorBody("""{"type":"timeout_error","message":"Request timed out"}""") to "ServiceUnavailable(statusCode=504, retryAfter=null)",
            errorBody("""{"type":"rate_limit_error","message":"Too many requests"}""") to "RateLimited(retryAfter=null)",
        )

        for ((data, expected) in cases) {
            val (received, error) = collectUntilError(data)

            assertEquals(listOf<LKAIChatStreamEvent>(LKAIChatStreamEvent.TextDelta("Hel")), received, data)
            assertEquals(expected, error.describe(), data)
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Error event in the middle of a stream
    // spectra-scenario: kotlin-anthropic-provider / Error event in the middle of a stream / error events
    @Test
    fun stream_交出文字後收到沒有error物件的error事件_先交出文字再以格式錯誤失敗() = runTest {
        val (received, error) = collectUntilError("""{"type":"error"}""")

        assertEquals(listOf<LKAIChatStreamEvent>(LKAIChatStreamEvent.TextDelta("Hel")), received)
        assertTrue(error is LKAIException.InvalidResponse && error.reason.startsWith("Malformed stream event"), error.describe())
    }

    // spectra-scenario: kotlin-anthropic-provider / Read at most 65,536 bytes of an error body
    // spectra-scenario: kotlin-anthropic-provider / Read at most 65,536 bytes of an error body / error body sizes
    @Test
    fun stream_錯誤內容剛好與超過65536位元組_只讀前65536位元組再分類() = runTest {
        // 錯誤內容的位元組數、預期的錯誤（null 表示預期 developerMessage 是 message 本身）
        val cases = listOf(65_536 to null, 65_537 to "InvalidRequest(developerMessage=null)")

        for ((size, expected) in cases) {
            val prefix = """{"type":"error","error":{"type":"invalid_request_error","message":""""
            val suffix = """"}}"""
            val message = "a".repeat(size - prefix.length - suffix.length)
            val body = prefix + message + suffix
            assertEquals(size, body.encodeToByteArray().size)
            val recording = LKAIRecordingEngine { respondStatus(400, body = body) }

            val error = assertFailsWith<LKAIException> {
                LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect()
            }

            assertEquals(expected ?: "InvalidRequest(developerMessage=$message)", error.describe(), "錯誤內容 $size 位元組")
        }
    }

    /** Messages API 的錯誤內容：最外層的 `type` 是 `error`，[error] 是 `error` 物件的 JSON。 */
    private fun errorBody(error: String): String = """{"type":"error","error":$error}"""

    /** 收集交出 `Hel` 之後送出 [errorData] 這則 `error` 事件的串流，回傳收到的事件與最後的錯誤。 */
    private suspend fun collectUntilError(errorData: String): Pair<List<LKAIChatStreamEvent>, LKAIException> {
        val events = with(LKAnthropicTestEvents) {
            listOf(messageStart(), textBlockStart(), textDelta("Hel"), LKAIServerSentEvent(event = "error", data = errorData))
        }
        val recording = LKAIRecordingEngine { respondEvents(events) }
        val received = mutableListOf<LKAIChatStreamEvent>()

        val error = assertFailsWith<LKAIException> {
            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect { received += it }
        }
        return received to error
    }
}
