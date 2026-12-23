package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIDefaultHttpError
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIJsonFormatException
import io.github.leoho0722.lkaikit.LKAIJsonObjectReader
import io.github.leoho0722.lkaikit.LKAIUnrecognizedStreamError

/**
 * Interactions API 的錯誤內容，HTTP 錯誤回應的 `error` 物件、串流中的 `error` 事件與失敗的互動共用。
 * 移植自 Swift 版的 `LKGeminiErrorBody.Detail`；另一種 HTTP 錯誤格式見 [LKGeminiGoogleErrorBody]。
 *
 * @param code 錯誤代碼，沒有時為 `null`。
 * @param message 錯誤訊息，沒有時為 `null`。
 */
internal class LKGeminiErrorBody(val code: String?, val message: String?) {

    /**
     * 分類 HTTP 錯誤回應。被擋下與額度的代碼優先於狀態碼，所以 400 可能是拒答，429 可能是額度用完。
     *
     * @param statusCode HTTP 狀態碼。
     * @return 對應的錯誤；沒有更明確的規則時為 `null`，由共同流程改用預設分類。
     */
    fun httpException(statusCode: Int): LKAIException? = when (code) {
        in BLOCKED_CODES -> LKAIException.Refused(detail = code)
        in QUOTA_CODES -> LKAIException.QuotaExceeded()
        else -> LKAIDefaultHttpError.invalidRequest(statusCode, developerMessage = message)
    }

    /** 串流中的 `error` 事件與失敗的互動要丟出的錯誤，都不帶等待時間；對應不到時依共用的規則。 */
    fun streamException(): LKAIException = when (code) {
        in BLOCKED_CODES -> LKAIException.Refused(detail = code)
        in QUOTA_CODES -> LKAIException.QuotaExceeded()
        "rate_limit_exceeded", "too_many_requests" -> LKAIException.RateLimited(retryAfter = null)
        "api_error" -> LKAIException.ServiceUnavailable(statusCode = 500, retryAfter = null)
        "bad_gateway" -> LKAIException.ServiceUnavailable(statusCode = 502, retryAfter = null)
        "service_unavailable" -> LKAIException.ServiceUnavailable(statusCode = 503, retryAfter = null)
        "deadline_exceeded", "gateway_timeout" -> LKAIException.ServiceUnavailable(statusCode = 504, retryAfter = null)
        "authentication" -> LKAIException.InvalidApiKey()
        "permission_denied" -> LKAIException.PermissionDenied()
        "invalid_request" -> LKAIException.InvalidRequest(developerMessage = message)
        else -> LKAIUnrecognizedStreamError.from(code = code, message = message)
    }

    companion object {

        /** 輸入或回答被擋下的代碼。 */
        private val BLOCKED_CODES = setOf(
            "safety",
            "jailbreak",
            "prohibited_content",
            "blocklist",
            "recitation",
            "language",
            "spii",
            "content_blocked",
            "image_safety",
            "image_prohibited_content",
            "image_recitation",
            "image_other",
        )

        /** 額度或餘額用完的代碼；重試不會成功，所以不是 [LKAIException.RateLimited]。 */
        private val QUOTA_CODES = setOf("quota_exceeded", "payment_required")

        /**
         * 解析 HTTP 錯誤回應的內容。
         *
         * @param text 錯誤內容的文字。
         * @return 解析出的 `error` 物件；不是有 `error` 物件的 JSON 物件，或欄位的型別不符時為 `null`，由呼叫端改試 Google 通用格式。
         */
        fun parse(text: String): LKGeminiErrorBody? = try {
            decode(LKAIJsonObjectReader.parse(text, path = "body").requiredObject("error"))
        } catch (_: LKAIJsonFormatException) {
            null
        }

        /**
         * 讀取錯誤物件的欄位。
         *
         * @param error 錯誤物件；失敗的互動沒有回報任何錯誤時為 `null`，當成沒有代碼的錯誤。
         * @throws LKAIJsonFormatException 欄位的型別不符時。
         */
        fun decode(error: LKAIJsonObjectReader?): LKGeminiErrorBody =
            LKGeminiErrorBody(code = error?.optionalString("code"), message = error?.optionalString("message"))
    }
}
