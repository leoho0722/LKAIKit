package io.github.leoho0722.lkaikit

import kotlin.time.Duration

/**
 * 所有對話呼叫失敗時統一丟出的例外，以巢狀子類別區分失敗的種類，並以 [isRetryable] 標示原封不動再送一次請求是否可能成功。
 *
 * 取消不是這裡的種類：收集串流的 coroutine 被取消時，`CancellationException` 原樣往外傳。
 *
 * [message] 是每個種類固定的英文說明，不含金鑰、請求網址、服務的技術文字、拒答原因或底層例外的文字；
 * 細節只放在各種類的欄位裡，所以 App 可以把 [message] 或 `toString()` 寫進 log。
 * 不要把整個例外交給 log（例如 `Log.e(tag, "...", e)`）：stack trace 會連 `cause` 的文字一起印出，其中可能含有請求網址。
 *
 * 建構子是 `internal`，函式庫以外不能新增種類。之後可能新增種類，App 用 `when` 判斷種類時必須寫 `else`。
 * 各種類的建構子是公開的，App 的測試可以建立任何種類來驗證自己的錯誤處理。
 */
public abstract class LKAIException internal constructor(
    message: String,
    cause: Throwable?,
) : Exception(message, cause) {

    /**
     * 原封不動再送一次同樣的請求是否可能成功：限流、服務暫時無法使用與連線失敗是 `true`，其他種類是 `false`。
     *
     * 只依種類決定。App 已經關閉或取消 engine 時，失敗也是 [Transport]、這裡也是 `true`，但用同一個 engine 重試不會成功，
     * 所以自動重試要設次數上限。
     */
    public abstract val isRetryable: Boolean

    /**
     * API 金鑰或 access token 無效、過期或已撤銷，服務拒絕驗證身分；憑證含有可見 ASCII 以外的字元時，在送出請求前就丟出，
     * 不附 `cause`。以短效的 access token 建立 client 時，換新 token 並重新建立 client 後可能成功。
     */
    public class InvalidApiKey : LKAIException(message = "The API key is invalid.", cause = null) {
        override val isRetryable: Boolean get() = false
    }

    /**
     * 沒有權限使用這項服務；Gemini 沒帶 API 金鑰或金鑰是空字串時也是這一種。
     * 以 access token 建立 client 時，以同樣的設定換新 token 也不會成功。
     */
    public class PermissionDenied : LKAIException(message = "You don't have permission to use this service.", cause = null) {
        override val isRetryable: Boolean get() = false
    }

    /**
     * 短時間內送出太多請求，被服務限流。
     *
     * @property retryAfter 服務要求等待的時間；沒有提供或無法解讀時為 `null`，`null` 只代表不知道要等多久，不代表可以立刻重試。
     */
    public class RateLimited(
        public val retryAfter: Duration?,
    ) : LKAIException(message = "Too many requests. Please try again later.", cause = null) {
        override val isRetryable: Boolean get() = true
    }

    /** 帳號的用量上限或餘額已用完。 */
    public class QuotaExceeded : LKAIException(message = "The usage limit has been reached.", cause = null) {
        override val isRetryable: Boolean get() = false
    }

    /**
     * 服務暫時無法使用，例如過載或維護中。
     *
     * @property statusCode 服務回報的 HTTP 狀態碼；串流中途發生的錯誤沒有 HTTP 狀態碼，由供應商依錯誤類型指定。
     * @property retryAfter 服務要求等待的時間；沒有提供或無法解讀時為 `null`，串流中途的錯誤一律為 `null`。
     *   `null` 只代表不知道要等多久，不代表可以立刻重試。
     */
    public class ServiceUnavailable(
        public val statusCode: Int,
        public val retryAfter: Duration?,
    ) : LKAIException(message = "The service is temporarily unavailable. Please try again later.", cause = null) {
        override val isRetryable: Boolean get() = true
    }

    /**
     * 請求內容有問題，服務無法處理；也包含送出前的請求檢查沒有通過。
     *
     * @property developerMessage 給開發者看的英文技術文字：服務回報的訊息，或請求檢查指出的欄位；沒有時為 `null`。
     *   不放進 [message]，因為服務的訊息可能引用請求的內容。
     */
    public class InvalidRequest(
        public val developerMessage: String?,
    ) : LKAIException(message = "The request couldn't be processed.", cause = null) {
        override val isRetryable: Boolean get() = false
    }

    /**
     * AI 拒絕回應這個請求。
     *
     * @property detail 服務給的拒答原因，例如類別代碼或模型寫的說明文字；沒有時為 `null`。
     *   只適合記錄 log，不適合依內容判斷；模型寫的說明文字可能引用使用者的內容，記錄 log 時要比照使用者的內容處理。
     */
    public class Refused(
        public val detail: String?,
    ) : LKAIException(message = "The AI declined to respond to this request.", cause = null) {
        override val isRetryable: Boolean get() = false
    }

    /**
     * 網路連線失敗，例如沒有網路、連線逾時或讀取回應時連線中斷。
     *
     * @property cause engine 丟出的原始例外，供除錯用；它的文字可能含有請求網址，記錄 log 時不要直接印出。
     */
    public class Transport(
        override val cause: Throwable,
    ) : LKAIException(message = "Couldn't connect to the service. Check your network connection.", cause = cause) {
        override val isRetryable: Boolean get() = true
    }

    /**
     * 服務回傳的內容不符預期，無法解讀；也包含串流中服務回報、但函式庫不認得的錯誤代碼，以及送出或讀取時發生的非預期例外。
     *
     * 看到不認得的錯誤代碼時，不一定是函式庫或協定出錯，可能是服務新增了錯誤，原因在 [reason] 裡。
     *
     * @property reason 無法解讀的原因，給開發者除錯用；不認得的錯誤代碼時，帶服務的代碼與訊息。
     * @param cause 造成這個錯誤的例外；只有非預期的例外才有，其他情況為 `null`。
     */
    public class InvalidResponse(
        public val reason: String,
        cause: Throwable? = null,
    ) : LKAIException(message = "The service returned an unexpected response.", cause = cause) {
        override val isRetryable: Boolean get() = false
    }
}
