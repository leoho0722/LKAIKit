package io.github.leoho0722.lkaikit

import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds

/**
 * 供應商認不得錯誤內容時，以狀態碼與 `retry-after` 標頭分類的預設規則，所有供應商共用。
 * 移植自 Swift 版的 `LKAIError(httpStatusCode:retryAfter:)`。
 */
internal object LKAIDefaultHttpError {

    /**
     * 依狀態碼分類。
     *
     * @param statusCode 回應的 HTTP 狀態碼，不是 2xx。
     * @param retryAfter `retry-after` 標頭的原始值，沒有這個標頭時為 `null`。
     * @return 對應的錯誤。
     */
    fun from(statusCode: Int, retryAfter: String?): LKAIException = when (statusCode) {
        401 -> LKAIException.InvalidApiKey()
        402 -> LKAIException.QuotaExceeded()
        403 -> LKAIException.PermissionDenied()
        429 -> LKAIException.RateLimited(retryAfter = retryAfter(retryAfter))
        in 400..499 -> LKAIException.InvalidRequest(developerMessage = null)
        in 500..599 -> LKAIException.ServiceUnavailable(statusCode = statusCode, retryAfter = retryAfter(retryAfter))
        else -> LKAIException.InvalidResponse(reason = "Unexpected HTTP status $statusCode")
    }

    /**
     * 狀態碼的預設分類是無效請求時，回傳帶著服務訊息的 [LKAIException.InvalidRequest]。
     *
     * 供應商認得錯誤格式、但沒有更明確的規則時用它附上訊息；哪些狀態碼算無效請求只由 [from] 決定。
     * 移植自 Swift 版的 `LKAIError.defaultInvalidRequest(httpStatusCode:message:)`。
     *
     * @param statusCode 回應的 HTTP 狀態碼，不是 2xx。
     * @param developerMessage 服務的錯誤訊息，沒有時為 `null`。
     * @return 帶著 [developerMessage] 的錯誤；預設分類是其他種類時為 `null`。
     */
    fun invalidRequest(statusCode: Int, developerMessage: String?): LKAIException.InvalidRequest? =
        if (from(statusCode, retryAfter = null) is LKAIException.InvalidRequest) {
            LKAIException.InvalidRequest(developerMessage = developerMessage)
        } else {
            null
        }

    /**
     * 解析 `retry-after` 標頭的秒數，與 Swift 版的規則相同。
     *
     * 只接受至少一位、全部是 ASCII 數字 `0` 到 `9`、放得進 `Long` 的值；正負號、空白、小數、全形數字與 HTTP 日期都不接受。
     *
     * @param rawValue 標頭的原始值，沒有這個標頭時為 `null`。
     * @return 等待的時間；不接受的值為 `null`。
     */
    fun retryAfter(rawValue: String?): Duration? {
        if (rawValue.isNullOrEmpty() || rawValue.any { it !in '0'..'9' }) {
            return null
        }
        return rawValue.toLongOrNull()?.seconds
    }
}
