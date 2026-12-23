package io.github.leoho0722.lkaikit.openai

import io.github.leoho0722.lkaikit.LKAIDefaultHttpError
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIJsonFormatException
import io.github.leoho0722.lkaikit.LKAIJsonObjectReader
import io.github.leoho0722.lkaikit.LKAIUnrecognizedStreamError

/**
 * Responses API 的錯誤內容，HTTP 錯誤回應的 `error` 物件與串流中的錯誤共用。
 * 移植自 Swift 版的 `LKOpenAIErrorBody.Detail`。
 *
 * @param type 錯誤的類型 `error.type`，沒有時為 `null`；平的格式的 `error` 事件一律是 `null`，因為那裡的 `type` 是事件的種類。
 * @param code 錯誤代碼，沒有時為 `null`。
 * @param message 錯誤訊息，沒有時為 `null`。
 */
internal class LKOpenAIErrorBody(val type: String?, val code: String?, val message: String?) {

    /** 是否為額度用完：`code` 是額度的代碼，或 `type` 是 `insufficient_quota`。 */
    private val isQuotaExhausted: Boolean
        get() = code in QUOTA_CODES || type == "insufficient_quota"

    /**
     * 分類 HTTP 錯誤回應。政策與額度的代碼優先於狀態碼，所以 403 可能是拒答，429 可能是額度用完。
     *
     * @param statusCode HTTP 狀態碼。
     * @return 對應的錯誤；沒有更明確的規則時為 `null`，由共同流程改用預設分類。
     */
    fun httpException(statusCode: Int): LKAIException? = when {
        code in POLICY_CODES -> LKAIException.Refused(detail = code)
        isQuotaExhausted -> LKAIException.QuotaExceeded()
        else -> LKAIDefaultHttpError.invalidRequest(statusCode, developerMessage = message)
    }

    /**
     * 串流中的 `error` 事件與 `response.failed` 要丟出的錯誤，都不帶等待時間；對應不到時依共用的規則。
     * 沒有代碼、[type] 是 `invalid_request_error` 時是無效請求：重試不會成功，不能當成服務不可用。
     */
    fun streamException(): LKAIException = when {
        code in POLICY_CODES -> LKAIException.Refused(detail = code)
        isQuotaExhausted -> LKAIException.QuotaExceeded()
        code == null && type == "invalid_request_error" -> LKAIException.InvalidRequest(developerMessage = message)
        else -> streamExceptionByCode()
    }

    private fun streamExceptionByCode(): LKAIException = when (code) {
        "rate_limit_exceeded", "slow_down" -> LKAIException.RateLimited(retryAfter = null)
        "server_is_overloaded" -> LKAIException.ServiceUnavailable(statusCode = 503, retryAfter = null)
        "server_error", "vector_store_timeout" -> LKAIException.ServiceUnavailable(statusCode = 500, retryAfter = null)
        "invalid_prompt", "data_residency_mismatch", "context_length_exceeded" ->
            LKAIException.InvalidRequest(developerMessage = message)
        else -> LKAIUnrecognizedStreamError.from(code = code, message = message)
    }

    companion object {

        /** 服務依使用政策擋下請求或回答的代碼。 */
        private val POLICY_CODES = setOf("cyber_policy", "bio_policy", "misalignment_policy_violation")

        /** 額度用完或達到花費上限的代碼；重試不會成功，所以不是 [LKAIException.RateLimited]。 */
        private val QUOTA_CODES = setOf(
            "insufficient_quota",
            "billing_hard_limit_reached",
            "credit_balance_exhausted",
            "organization_spend_limit_exceeded",
            "project_spend_limit_exceeded",
            "organization_usage_limit_exceeded",
            "api_key_spend_limit_exceeded",
        )

        /**
         * 解析 HTTP 錯誤回應的內容。
         *
         * @param text 錯誤內容的文字。
         * @return 解析出的 `error` 物件；不是有 `error` 物件的 JSON 物件，或欄位的型別不符時為 `null`，由呼叫端改用預設分類。
         */
        fun parse(text: String): LKOpenAIErrorBody? = try {
            decodeErrorObject(LKAIJsonObjectReader.parse(text, path = "body").requiredObject("error"))
        } catch (_: LKAIJsonFormatException) {
            null
        }

        /**
         * 讀取串流中的 `error` 事件，兩種格式都接受：錯誤放在巢狀的 `error` 物件，或 `code` 與 `message` 在最外層。
         * API reference 只寫後者，實際的 API 也會送前者。
         *
         * @param event `error` 事件的資料。
         * @throws LKAIJsonFormatException 欄位的型別不符時。
         */
        fun decodeErrorEvent(event: LKAIJsonObjectReader): LKOpenAIErrorBody =
            event.optionalObject("error")?.let(::decodeErrorObject) ?: decodeCodeAndMessage(event)

        /**
         * 讀取 `response.failed` 的 `response.error`。文件只寫 `code` 與 `message`，實際也會帶 `type`；
         * 它不在文件裡，所以型別不是字串時當成沒有，不算格式錯誤。
         *
         * @param error `response.error`；沒有時為 `null`，當成沒有代碼的錯誤。
         * @throws LKAIJsonFormatException 欄位的型別不符時。
         */
        fun decodeFailedResponse(error: LKAIJsonObjectReader?): LKOpenAIErrorBody =
            decodeCodeAndMessage(error, type = error?.stringOrNull("type"))

        private fun decodeErrorObject(error: LKAIJsonObjectReader): LKOpenAIErrorBody = LKOpenAIErrorBody(
            type = error.optionalString("type"),
            code = error.optionalString("code"),
            message = error.optionalString("message"),
        )

        private fun decodeCodeAndMessage(error: LKAIJsonObjectReader?, type: String? = null): LKOpenAIErrorBody =
            LKOpenAIErrorBody(
                type = type,
                code = error?.optionalString("code"),
                message = error?.optionalString("message"),
            )
    }
}
