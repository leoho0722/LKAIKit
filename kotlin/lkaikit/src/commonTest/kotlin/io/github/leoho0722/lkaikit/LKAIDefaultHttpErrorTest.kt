package io.github.leoho0722.lkaikit

import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.time.Duration.Companion.seconds

class LKAIDefaultHttpErrorTest {

    // spectra-scenario: kotlin-chat-client / Classify status codes without a provider error body
    // spectra-scenario: kotlin-chat-client / Classify status codes without a provider error body / status codes
    @Test
    fun stream_各種狀態碼與retryAfter_依預設規則分類() = runTest {
        // 狀態碼、retry-after 標頭（null 表示沒有這個標頭）、預期的種類與欄位
        val cases = listOf(
            Triple(401, null, "InvalidApiKey"),
            Triple(402, null, "QuotaExceeded"),
            Triple(403, null, "PermissionDenied"),
            Triple(404, null, "InvalidRequest(developerMessage=null)"),
            Triple(429, "7", "RateLimited(retryAfter=7s)"),
            Triple(429, "+7", "RateLimited(retryAfter=null)"),
            Triple(429, "Wed, 21 Oct 2026 07:28:00 GMT", "RateLimited(retryAfter=null)"),
            Triple(503, "30", "ServiceUnavailable(statusCode=503, retryAfter=30s)"),
            Triple(503, "", "ServiceUnavailable(statusCode=503, retryAfter=null)"),
            Triple(302, null, "InvalidResponse(reason=Unexpected HTTP status 302)"),
        )

        for ((status, retryAfter, expected) in cases) {
            val headers = retryAfter?.let { mapOf("retry-after" to it) } ?: emptyMap()
            val recording = LKAIRecordingEngine { respondStatus(status, headers = headers) }
            val client = LKAIFakeChatClient(recording.engine)

            val error = assertFailsWith<LKAIException> { client.stream(validRequest).collect() }

            assertEquals(expected, error.describe(), "狀態碼 $status，retry-after「$retryAfter」")
        }
    }

    // spectra-scenario: kotlin-chat-client / Classify status codes without a provider error body
    // spectra-scenario: kotlin-chat-client / Classify status codes without a provider error body / status codes
    @Test
    fun retryAfter_各種標頭值_只接受純ASCII數字的秒數() {
        assertEquals(0.seconds, LKAIDefaultHttpError.retryAfter("0"))
        assertEquals(7.seconds, LKAIDefaultHttpError.retryAfter("007"))
        assertEquals(Long.MAX_VALUE.seconds, LKAIDefaultHttpError.retryAfter("9223372036854775807"))
        for (rawValue in listOf(null, "", "+7", "-1", " 7", "7 ", "7.5", "１２", "9223372036854775808", "Wed, 21 Oct 2026 07:28:00 GMT")) {
            assertNull(LKAIDefaultHttpError.retryAfter(rawValue), "retry-after「$rawValue」")
        }
    }

    // spectra-scenario: kotlin-openai-provider / Classify HTTP error responses
    // spectra-scenario: kotlin-gemini-provider / Classify HTTP error responses
    @Test
    fun invalidRequest_預設分類是無效請求的狀態碼_回傳帶訊息的InvalidRequest() {
        for (statusCode in listOf(400, 404, 409, 413, 422)) {
            val error = LKAIDefaultHttpError.invalidRequest(statusCode, developerMessage = "Bad request")

            assertEquals("InvalidRequest(developerMessage=Bad request)", error?.describe(), "狀態碼 $statusCode")
            assertEquals(
                "InvalidRequest(developerMessage=null)",
                LKAIDefaultHttpError.invalidRequest(statusCode, developerMessage = null)?.describe(),
                "狀態碼 $statusCode，沒有訊息",
            )
        }
    }

    // spectra-scenario: kotlin-openai-provider / Classify HTTP error responses
    // spectra-scenario: kotlin-gemini-provider / Classify HTTP error responses
    @Test
    fun invalidRequest_預設分類是其他種類的狀態碼_回傳null() {
        for (statusCode in listOf(401, 402, 403, 429, 500, 302)) {
            assertNull(LKAIDefaultHttpError.invalidRequest(statusCode, developerMessage = "Bad request"), "狀態碼 $statusCode")
        }
    }

    // spectra-scenario: kotlin-chat-client / Catch every kind through the base class
    @Test
    fun stream_狀態碼401_以LKAIException接住的是InvalidApiKey() = runTest {
        val recording = LKAIRecordingEngine { respondStatus(401) }
        var caught: LKAIException? = null

        try {
            LKAIFakeChatClient(recording.engine).stream(validRequest).collect()
        } catch (error: LKAIException) {
            caught = error
        }

        assertIs<LKAIException.InvalidApiKey>(caught)
    }
}
