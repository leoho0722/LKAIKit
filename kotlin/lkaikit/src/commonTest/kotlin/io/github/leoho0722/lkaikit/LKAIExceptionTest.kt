package io.github.leoho0722.lkaikit

import kotlinx.io.IOException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.time.Duration.Companion.seconds

class LKAIExceptionTest {

    // spectra-scenario: kotlin-chat-client / Report retryability of each kind
    @Test
    fun 每個種類_讀取isRetryable_與spec的表相同() {
        val cases: List<Pair<LKAIException, Boolean>> = listOf(
            LKAIException.InvalidApiKey() to false,
            LKAIException.PermissionDenied() to false,
            LKAIException.RateLimited(retryAfter = null) to true,
            LKAIException.QuotaExceeded() to false,
            LKAIException.ServiceUnavailable(statusCode = 503, retryAfter = null) to true,
            LKAIException.InvalidRequest(developerMessage = null) to false,
            LKAIException.Refused(detail = null) to false,
            LKAIException.Transport(cause = IOException("connection reset")) to true,
            LKAIException.InvalidResponse(reason = "bad") to false,
        )

        for ((error, expected) in cases) {
            assertEquals(expected, error.isRetryable, error::class.simpleName)
        }
    }

    // spectra-scenario: kotlin-chat-client / Report retryability of each kind
    @Test
    fun 每個種類_建立時給的欄位_原樣保留() {
        val ioException = IOException("connection reset")
        val unexpected = IllegalStateException("boom")

        assertEquals(7.seconds, LKAIException.RateLimited(retryAfter = 7.seconds).retryAfter)
        assertNull(LKAIException.RateLimited(retryAfter = null).retryAfter)
        val serviceUnavailable = LKAIException.ServiceUnavailable(statusCode = 529, retryAfter = 30.seconds)
        assertEquals(529, serviceUnavailable.statusCode)
        assertEquals(30.seconds, serviceUnavailable.retryAfter)
        assertEquals("max_tokens: too large", LKAIException.InvalidRequest(developerMessage = "max_tokens: too large").developerMessage)
        assertEquals("cyber", LKAIException.Refused(detail = "cyber").detail)
        assertSame(ioException, LKAIException.Transport(cause = ioException).cause)
        assertEquals("bad", LKAIException.InvalidResponse(reason = "bad").reason)
        assertNull(LKAIException.InvalidResponse(reason = "bad").cause)
        val withCause = LKAIException.InvalidResponse(reason = "Unexpected error: IllegalStateException", cause = unexpected)
        assertSame(unexpected, withCause.cause)
    }

    // spectra-scenario: kotlin-chat-client / Keep provider text out of the message
    @Test
    fun 每個種類_讀取message_是固定的英文說明() {
        val cases: List<Pair<LKAIException, String>> = listOf(
            LKAIException.InvalidApiKey() to "The API key is invalid.",
            LKAIException.PermissionDenied() to "You don't have permission to use this service.",
            LKAIException.RateLimited(retryAfter = 7.seconds) to "Too many requests. Please try again later.",
            LKAIException.QuotaExceeded() to "The usage limit has been reached.",
            LKAIException.ServiceUnavailable(statusCode = 503, retryAfter = 30.seconds) to
                "The service is temporarily unavailable. Please try again later.",
            LKAIException.InvalidRequest(developerMessage = "max_tokens: too large") to "The request couldn't be processed.",
            LKAIException.Refused(detail = "cyber") to "The AI declined to respond to this request.",
            LKAIException.Transport(cause = IOException("timed out")) to
                "Couldn't connect to the service. Check your network connection.",
            LKAIException.InvalidResponse(reason = "Unexpected HTTP status 302") to "The service returned an unexpected response.",
        )

        for ((error, expected) in cases) {
            assertEquals(expected, error.message, error::class.simpleName)
        }
    }

    // spectra-scenario: kotlin-chat-client / Keep provider text out of the message
    @Test
    fun 含服務文字的錯誤_讀取message與toString_不含服務文字與網址() {
        val errors = listOf(
            LKAIException.InvalidRequest(developerMessage = "max_tokens: too large"),
            LKAIException.Refused(detail = "cyber"),
            LKAIException.Transport(cause = IOException("https://api.anthropic.com/v1/messages timed out")),
        )

        for (error in errors) {
            for (text in listOf(error.message.orEmpty(), error.toString())) {
                for (forbidden in listOf("max_tokens: too large", "cyber", "https://")) {
                    assertFalse(text.contains(forbidden), "${error::class.simpleName} 的「$text」含有「$forbidden」")
                }
            }
        }
    }
}
