package io.github.leoho0722.lkaikit

/**
 * 串流開始後服務回報的錯誤對應不到任何種類時，所有供應商共用的規則。
 * 移植自 Swift 版的 `LKAIError.unrecognizedStreamError(code:message:)`。
 */
internal object LKAIUnrecognizedStreamError {

    /**
     * 依有沒有錯誤代碼決定要丟出的錯誤。
     *
     * @param code 服務的錯誤代碼，沒有時為 `null`。
     * @param message 服務的錯誤訊息，沒有時為 `null`。
     * @return 有錯誤代碼時是 [LKAIException.InvalidResponse]，`reason` 帶代碼與訊息；
     *   沒有時當成服務端的錯誤，是狀態碼 500、沒有等待時間的 [LKAIException.ServiceUnavailable]。
     */
    fun from(code: String?, message: String?): LKAIException {
        if (code == null) {
            return LKAIException.ServiceUnavailable(statusCode = 500, retryAfter = null)
        }
        return LKAIException.InvalidResponse(reason = "Unrecognized stream error code $code: ${message ?: "no message"}")
    }
}
