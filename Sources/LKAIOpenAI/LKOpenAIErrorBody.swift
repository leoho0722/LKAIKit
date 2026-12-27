//
//  LKOpenAIErrorBody.swift
//  LKAIOpenAI
//
//  Created by Leo Ho on 2026/11/22.
//

import LKAICore

/// OpenAI 的錯誤內容，HTTP 錯誤回應、串流中的 `error` 事件與 `response.failed` 的 `response.error` 共用這個格式
///
/// - Note: HTTP 錯誤回應的外層是 `{"error": {…}}`，以 `init?(text:)` 解碼，分類用的是裡面的 `error` 物件
/// - Note: `error` 事件有兩種格式：錯誤內容在巢狀的 `error` 物件，或直接放在事件的最外層；兩種都解成 `Detail`，
///   由 `LKOpenAIStreamEvent` 決定讀哪一層
/// - Note: 放在最外層時，`type` 是事件種類，固定為 `error`，不是錯誤類型；它不等於分類用到的任何錯誤類型，不影響分類
/// - Note: `response.failed` 的 `response.error` 也解成 `Detail`；文件只寫 `code` 與 `message`，實際也會帶 `type`
/// - Note: `message`、`type`、`code` 都是 Optional，缺少或為 null 都能解碼，所以缺 `message` 的額度錯誤仍能判斷成額度用完
/// - Note: `LKOpenAIClient` 與 `LKOpenAICodexClient` 共用，修改前見 `docs/adding-a-provider.md` 第 3 章
///   「沿用那一家的實作」那一條的反向義務
struct LKOpenAIErrorBody: Decodable {

    // MARK: - Properties

    /// 錯誤的細節，`error.code` 與 `error.type` 決定分類
    let error: Detail

    // MARK: - Init

    /// 解碼 HTTP 錯誤回應的內容；不是合法的 JSON，或缺少 `error` 物件時為 nil，呼叫端改用預設分類
    ///
    /// - Parameter text: 錯誤回應的內容，一段 JSON 文字
    init?(text: String) {
        let decoded = try? LKAISnakeCaseJSON.decode(Self.self, from: text) // 失敗可忽略，因為會改用預設分類
        guard let body = decoded else {
            return nil
        }
        self = body
    }
}

// MARK: - Nested Types

extension LKOpenAIErrorBody {

    /// 錯誤的細節：`code` 與 `type` 決定分類，`message` 是給開發者看的文字
    struct Detail: Decodable {

        /// 給開發者看的訊息，例如 `The model 'gpt-0' does not exist.`；沒有或為 null 時為 nil
        let message: String?

        /// 錯誤類型，例如 `insufficient_quota`；沒有或為 null 時為 nil
        let type: String?

        /// 錯誤代碼，例如 `rate_limit_exceeded`；沒有或為 null 時為 nil
        let code: String?

        /// 是否為政策性阻擋，也就是 `code` 是 `cyber_policy`、`bio_policy` 或 `misalignment_policy_violation`
        ///
        /// - Note: 只看 `code`，HTTP 與串流兩條路徑共用
        var isPolicyViolation: Bool {
            guard let code else {
                return false
            }
            return switch code {
            case "cyber_policy", "bio_policy", "misalignment_policy_violation":
                true

            default:
                false
            }
        }

        /// 是否為額度或帳務用完，也就是 `type` 是 `insufficient_quota`，或 `code` 是額度與帳務的代碼
        ///
        /// - Note: HTTP 與串流兩條路徑共用
        /// - Note: OpenAI 新增額度代碼時，`type` 仍是 `insufficient_quota`，所以不認得代碼也能判斷
        var isQuotaExhausted: Bool {
            if type == "insufficient_quota" {
                return true
            }
            guard let code else {
                return false
            }
            return switch code {
            case "insufficient_quota", "billing_hard_limit_reached", "credit_balance_exhausted",
                    "organization_spend_limit_exceeded", "project_spend_limit_exceeded",
                    "organization_usage_limit_exceeded", "api_key_spend_limit_exceeded":
                true

            default:
                false
            }
        }

        /// 串流中的 `error` 事件與 `response.failed` 依 `code` 與 `type` 對應成的錯誤
        ///
        /// - Note: 串流中沒有 HTTP 標頭可讀，所以限流與服務不可用都不帶等待時間
        /// - Note: 沒有代碼、`type` 是 `invalid_request_error` 時是無效請求：重試不會成功，不能當成服務不可用
        /// - Note: 其餘沒有代碼的錯誤與不認得的代碼，都依 chat-client「Unrecognized stream errors」的共同規則，
        ///   由 `LKAIError.unrecognizedStreamError(code:message:)` 回報
        var streamError: LKAIError {
            if isPolicyViolation {
                return .refused(detail: code)
            }
            if isQuotaExhausted {
                return .quotaExceeded
            }
            guard let code else {
                return type == "invalid_request_error"
                    ? .invalidRequest(message: message)
                    : .unrecognizedStreamError(code: nil, message: message)
            }
            switch code {
            case "rate_limit_exceeded", "slow_down":
                return .rateLimited(retryAfter: nil)

            case "server_is_overloaded":
                return .serviceUnavailable(statusCode: 503, retryAfter: nil)

            case "server_error", "vector_store_timeout":
                return .serviceUnavailable(statusCode: 500, retryAfter: nil)

            case "invalid_prompt", "data_residency_mismatch", "context_length_exceeded":
                return .invalidRequest(message: message)

            default:
                return .unrecognizedStreamError(code: code, message: message)
            }
        }

        /// 把代碼放在 `message` 前面，寫成一段給開發者看的文字，讓錯誤保留服務的代碼
        ///
        /// - Parameter label: 放在最前面的代碼，由呼叫端決定取自 `type` 還是 `code`
        /// - Returns: `<代碼>: <message>`；`message` 沒有、為 null 或只含空白時只有代碼
        func message(labeledWith label: String) -> String {
            guard let message, message.contains(where: { !$0.isWhitespace }) else {
                return label
            }
            return "\(label): \(message)"
        }

        /// 依 HTTP 狀態碼與錯誤內容對應成錯誤，依序套用第一條符合的規則；都不符合時為 nil，由呼叫端改用預設的狀態碼分類
        ///
        /// - Parameter statusCode: HTTP 回應的狀態碼
        /// - Returns: 政策性阻擋為拒答；額度用完為 `quotaExceeded`；
        ///   預設分類歸為無效請求的狀態碼為帶訊息的無效請求；其餘為 nil
        /// - Note: 政策性阻擋與額度優先於狀態碼，所以 403 與 429 也可能是拒答或額度用完
        /// - Note: 無效請求交給 `LKAIError.defaultInvalidRequest(httpStatusCode:message:)`，
        ///   狀態碼依預設分類判斷，這裡不再列出
        /// - Note: 額度用完不讀 `retry-after`，OpenAI 寫明它不表示額度或帳務問題可以靠重試解決
        func httpError(statusCode: Int) -> LKAIError? {
            if isPolicyViolation {
                return .refused(detail: code)
            }
            if isQuotaExhausted {
                return .quotaExceeded
            }
            return LKAIError.defaultInvalidRequest(httpStatusCode: statusCode, message: message)
        }
    }
}
