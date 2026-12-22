package io.github.leoho0722.lkaikit.anthropic

import io.github.leoho0722.lkaikit.LKAIDefaultHttpError
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIJsonFormatException
import io.github.leoho0722.lkaikit.LKAIJsonObjectReader
import io.github.leoho0722.lkaikit.LKAIUnrecognizedStreamError

/**
 * Messages API 錯誤內容的 `error` 物件，HTTP 錯誤回應與串流中的 `error` 事件共用。
 * 移植自 Swift 版的 `LKAnthropicErrorBody.Detail`。
 *
 * @param type `error.type`，沒有時為 `null`。
 * @param message `error.message`，沒有時為 `null`。
 * @param errorCode `error.details.error_code`，沒有時為 `null`。
 */
internal class LKAnthropicErrorBody(val type: String?, val message: String?, val errorCode: String?) {

    /**
     * 依 `error.type` 分類。
     *
     * @param statusCode HTTP 狀態碼；串流中的 `error` 事件沒有，為 `null`，服務端錯誤改用 `error.type` 對應的狀態碼。
     * @param retryAfter `retry-after` 標頭的原始值；串流中沒有，為 `null`。
     * @return 對應的錯誤；沒有 `error.type` 或類型不認得時為 `null`，不猜。
     */
    fun lkaiException(statusCode: Int?, retryAfter: String?): LKAIException? = when (type) {
        "authentication_error" -> LKAIException.InvalidApiKey()
        "permission_error" -> LKAIException.PermissionDenied()
        "billing_error" -> LKAIException.QuotaExceeded()
        "rate_limit_error" -> if (errorCode == "enforced_spend_limit_reached") {
            LKAIException.QuotaExceeded()
        } else {
            LKAIException.RateLimited(retryAfter = LKAIDefaultHttpError.retryAfter(retryAfter))
        }
        "invalid_request_error" -> if (message?.startsWith("You have reached your specified") == true) {
            LKAIException.QuotaExceeded()
        } else {
            LKAIException.InvalidRequest(developerMessage = message)
        }
        "not_found_error", "request_too_large" -> LKAIException.InvalidRequest(developerMessage = message)
        "api_error" -> serviceUnavailable(statusCode ?: 500, retryAfter)
        "overloaded_error" -> serviceUnavailable(statusCode ?: 529, retryAfter)
        "timeout_error" -> serviceUnavailable(statusCode ?: 504, retryAfter)
        else -> null
    }

    /** 串流中的 `error` 事件要丟出的錯誤；對應不到時依共用的規則，以 `error.type` 為錯誤代碼。 */
    fun streamException(): LKAIException =
        lkaiException(statusCode = null, retryAfter = null) ?: LKAIUnrecognizedStreamError.from(code = type, message = message)

    private fun serviceUnavailable(statusCode: Int, retryAfter: String?): LKAIException =
        LKAIException.ServiceUnavailable(statusCode = statusCode, retryAfter = LKAIDefaultHttpError.retryAfter(retryAfter))

    companion object {

        /**
         * 解析 HTTP 錯誤回應的內容。
         *
         * @param text 錯誤內容的文字。
         * @return 解析出的 `error` 物件；不是有 `error` 物件的 JSON 物件，或欄位的型別不符時為 `null`，由呼叫端改用預設分類。
         */
        fun parse(text: String): LKAnthropicErrorBody? = try {
            decode(LKAIJsonObjectReader.parse(text, path = "body").requiredObject("error"))
        } catch (_: LKAIJsonFormatException) {
            null
        }

        /**
         * 讀取 `error` 物件的欄位。
         *
         * @throws LKAIJsonFormatException 欄位的型別不符時。
         */
        fun decode(error: LKAIJsonObjectReader): LKAnthropicErrorBody = LKAnthropicErrorBody(
            type = error.optionalString("type"),
            message = error.optionalString("message"),
            errorCode = error.optionalObject("details")?.optionalString("error_code"),
        )
    }
}
