//
//  LKAIError.swift
//  LKAICore
//
//  Created by Leo Ho on 2026/11/21.
//

import Foundation

/// 所有對話呼叫失敗時統一丟出的錯誤，依失敗的種類分類，並標示原封不動再送一次請求是否可能成功
///
/// - Note: 之後可能新增 case，App 對它做 `switch` 時必須寫 `@unknown default`
@nonexhaustive
public enum LKAIError: Error, Equatable, Sendable {

    /// API 金鑰或 access token 無效、過期或已撤銷，供應商拒絕驗證身分
    ///
    /// - Note: 以短效的 access token 建立 client 時，換新 token 並重新建立 client 後可能成功
    case invalidAPIKey

    /// 沒有權限使用這項服務；Gemini 沒帶 API 金鑰或金鑰是空字串時也是這一種
    ///
    /// - Note: 以 access token 建立 client 時，以同樣的設定換新 token 也不會成功
    case permissionDenied

    /// 短時間內送出太多請求，被供應商限流
    ///
    /// - Parameter retryAfter: 供應商要求等待的時間；沒有提供或無法解讀時為 nil
    case rateLimited(retryAfter: Duration?)

    /// 帳號的用量上限或餘額已用完
    case quotaExceeded

    /// 供應商的服務暫時無法使用，例如過載或維護中
    ///
    /// - Parameters:
    ///   - statusCode: 供應商回報的 HTTP 狀態碼；串流中途發生的錯誤沒有 HTTP 狀態碼，由供應商依錯誤類型指定
    ///   - retryAfter: 供應商要求等待的時間；沒有提供或無法解讀時為 nil，串流中途的錯誤一律為 nil
    /// - Note: nil 只代表不知道要等多久，不代表可以立刻重試
    /// - Note: 取狀態碼的寫法是 `case .serviceUnavailable(let statusCode, let retryAfter)`；
    ///   pattern 只寫 `statusCode:` 一個標籤、漏掉 `retryAfter` 時，取到的值會悄悄變成整個 tuple，編譯器沒有警告
    case serviceUnavailable(statusCode: Int, retryAfter: Duration?)

    /// 請求內容有問題，供應商無法處理
    ///
    /// - Parameter message: 供應商給開發者看的技術文字，不放進 `errorDescription`；沒有時為 nil
    case invalidRequest(message: String?)

    /// AI 拒絕回應這個請求
    ///
    /// - Parameter detail: 供應商給的拒答原因，各家格式不同，可能是類別代碼、錯誤代碼，或模型寫的說明文字
    /// - Note: 只適合記錄 log，不適合依內容判斷
    /// - Note: 模型寫的說明文字可能引用使用者的內容，記錄 log 時要比照使用者的內容處理
    case refused(detail: String?)

    /// 呼叫在完成前被取消
    case cancelled

    /// 網路連線失敗，例如沒有網路或連線逾時
    ///
    /// - Parameter underlying: 系統回報的原始網路錯誤，供除錯用
    case transport(underlying: URLError)

    /// 供應商回傳的內容不符預期，無法解讀；也包含串流中供應商回報、但本套件不認得的錯誤代碼
    ///
    /// - Parameter reason: 無法解讀的原因，給開發者除錯用；不認得的錯誤代碼時，帶供應商的代碼與訊息
    /// - Note: 看到不認得的錯誤代碼時，不一定是套件或協定出錯，可能是供應商新增了錯誤，原因在 `reason` 裡
    case invalidResponse(reason: String)

    // MARK: - Init

    /// 依 HTTP 狀態碼與 `retry-after` 標頭做預設分類；供應商自己的錯誤格式分類不了時才使用
    ///
    /// - Parameters:
    ///   - httpStatusCode: 回應的 HTTP 狀態碼，只應傳入 200 到 299 以外的狀態碼
    ///   - retryAfter: `retry-after` 標頭的原始值，沒有標頭時為 nil
    /// - Note: 401、402、403 分別是金鑰無效、用量用完、沒有權限，429 是限流，其他 4xx 是請求有問題
    /// - Note: 5xx 是服務不可用，其餘（含 1xx、3xx 與 600 以上）是無法解讀的回應
    /// - Note: 429 與 5xx 會讀 `retryAfter`，且只接受純 ASCII 數字的秒數；帶正負號、空白或 HTTP 日期都視為沒有提供
    package init(httpStatusCode: Int, retryAfter: String?) {
        switch httpStatusCode {
        case 401:
            self = .invalidAPIKey

        case 402:
            self = .quotaExceeded

        case 403:
            self = .permissionDenied

        case 429:
            self = .rateLimited(retryAfter: Self.retryDelay(from: retryAfter))

        case 400...499:
            self = .invalidRequest(message: nil)

        case 500...599:
            self = .serviceUnavailable(
                statusCode: httpStatusCode,
                retryAfter: Self.retryDelay(from: retryAfter)
            )

        default:
            self = .invalidResponse(reason: "Unexpected HTTP status \(httpStatusCode)")
        }
    }
}

// MARK: - Computed Properties

extension LKAIError {

    /// 是否值得原封不動再送一次同樣的請求：限流、服務不可用與網路失敗為 `true`，其餘為 `false`
    public var isRetryable: Bool {
        switch self {
        case .rateLimited, .serviceUnavailable, .transport:
            true

        case .invalidAPIKey, .permissionDenied, .quotaExceeded, .invalidRequest, .refused,
                .cancelled, .invalidResponse:
            false
        }
    }

    /// 這個錯誤的說明在 String Catalog 裡的 key，格式為 `error.lkai.<case 名稱>`
    ///
    /// - Note: 只在 `LKAICore` 與它的測試使用，讓說明與測試用同一個 key 查詢
    var localizationKey: String {
        switch self {
        case .invalidAPIKey:
            "error.lkai.invalidAPIKey"

        case .permissionDenied:
            "error.lkai.permissionDenied"

        case .rateLimited:
            "error.lkai.rateLimited"

        case .quotaExceeded:
            "error.lkai.quotaExceeded"

        case .serviceUnavailable:
            "error.lkai.serviceUnavailable"

        case .invalidRequest:
            "error.lkai.invalidRequest"

        case .refused:
            "error.lkai.refused"

        case .cancelled:
            "error.lkai.cancelled"

        case .transport:
            "error.lkai.transport"

        case .invalidResponse:
            "error.lkai.invalidResponse"
        }
    }
}

// MARK: - Internal Method

extension LKAIError {

    /// 預設分類歸為無效請求的狀態碼，把供應商給的訊息帶進 `.invalidRequest`；其他狀態碼回傳 nil
    ///
    /// - Parameters:
    ///   - httpStatusCode: 回應的 HTTP 狀態碼
    ///   - message: 供應商給的錯誤訊息；沒有時為 nil
    /// - Returns: `init(httpStatusCode:retryAfter:)` 把狀態碼分類為 `.invalidRequest` 時，
    ///   回傳帶 `message` 的 `.invalidRequest`；其餘為 nil，呼叫端回傳 nil，交給共同流程的預設分類
    /// - Note: 供應商的錯誤格式在處理完自己的專屬錯誤（例如拒答與額度）之後呼叫它，
    ///   讓預設分類歸為無效請求的狀態碼也能帶上供應商的訊息
    /// - Note: 只看 `init(httpStatusCode:retryAfter:)` 的分類，狀態碼只寫在那一處；
    ///   之後修改預設分類時，各供應商帶訊息的規則會一起跟著改
    /// - Note: `message` 為 nil 時，同樣回傳 `.invalidRequest(message: nil)`，結果與預設分類相同
    package static func defaultInvalidRequest(httpStatusCode: Int, message: String?) -> LKAIError? {
        let defaultError = LKAIError(httpStatusCode: httpStatusCode, retryAfter: nil)
        guard case .invalidRequest = defaultError else {
            return nil
        }
        return .invalidRequest(message: message)
    }

    /// 把串流來源丟出的錯誤轉成要交給 App 的錯誤，`LKAIChatStream` 與 `LKAIHTTPLines` 共用同一套規則
    ///
    /// - Parameters:
    ///   - error: 串流來源丟出的錯誤
    ///   - isCancelled: 迭代的 task 是否已被取消，呼叫端傳入 `Task.isCancelled`
    /// - Returns: 要交給 App 的錯誤；為 nil 表示串流應正常結束，包含 `isCancelled` 為 true 與取消類的錯誤
    /// - Note: 來源丟出 `CancellationError` 或 `.cancelled` 時為 nil
    /// - Note: 其他 `LKAIError` 原樣交出，不是 `LKAIError` 的錯誤轉成 `.invalidResponse`
    /// - Note: `isCancelled` 取決於呼叫端所在的 task，所以由呼叫端傳入；為 true 時一律回傳 nil，最先判斷
    static func streamFailure(for error: any Error, isCancelled: Bool) -> LKAIError? {
        if isCancelled {
            return nil
        }
        if error is CancellationError {
            return nil
        }
        guard let chatError = error as? LKAIError else {
            return .invalidResponse(reason: "Unexpected error: \(error)")
        }
        guard chatError != .cancelled else {
            return nil
        }
        return chatError
    }

    /// 串流開始後，供應商回報的錯誤對應不到任何已知的錯誤種類時，統一轉成要交給 App 的錯誤
    ///
    /// - Parameters:
    ///   - code: 供應商給的錯誤代碼；沒有任何代碼時為 nil
    ///   - message: 供應商給的錯誤訊息，只放進說明幫助除錯；沒有時為 nil
    /// - Returns: 有代碼時是 `.invalidResponse`，說明為
    ///   `Unrecognized stream error code <code>: <message>`，沒有訊息時 `<message>` 為 `no message`；
    ///   沒有代碼時是 `.serviceUnavailable(statusCode: 500, retryAfter: nil)`，不看 `message`
    /// - Note: 這是 chat-client「Unrecognized stream errors」的共同規則，各供應商串流中對應不到的錯誤都呼叫它
    /// - Note: 說明文字只在這裡組出，格式才不會因供應商而異
    /// - Note: 有代碼但不認得的錯誤一律不可重試，因為新代碼多半是政策性阻擋這類重送也不會成功的錯誤，
    ///   當成可重試會讓 App 自動重送被擋下的請求
    /// - Note: 完全沒有代碼時沒有任何線索可判斷，當成服務暫時無法使用，可重試
    /// - Note: 只用在串流；HTTP 錯誤回應有狀態碼可以判斷，供應商分類不了時改用預設的狀態碼分類
    package static func unrecognizedStreamError(code: String?, message: String?) -> LKAIError {
        guard let code else {
            return .serviceUnavailable(statusCode: 500, retryAfter: nil)
        }
        return .invalidResponse(
            reason: "Unrecognized stream error code \(code): \(message ?? "no message")"
        )
    }

    /// 把錯誤帶的供應商文字中出現的憑證換成 `[REDACTED]`
    ///
    /// - Parameter credential: client 建立時收到的憑證
    /// - Returns: 種類相同的錯誤，無效請求的訊息、拒答的原因與無效回應的說明都已遮蔽；其他錯誤不變
    /// - Note: 供應商可能在錯誤訊息中回顯憑證，App 常把這些文字寫進 log，所以共同流程交出錯誤前先遮蔽
    /// - Note: `switch` 列出每個 case，之後新增帶文字的 case 時會編譯失敗，不會忘記遮蔽
    func redacting(_ credential: LKAIAPIKey) -> LKAIError {
        switch self {
        case .invalidRequest(let message):
            .invalidRequest(message: message.map(credential.redactingKey(in:)))

        case .refused(let detail):
            .refused(detail: detail.map(credential.redactingKey(in:)))

        case .invalidResponse(let reason):
            .invalidResponse(reason: credential.redactingKey(in: reason))

        case .invalidAPIKey, .permissionDenied, .rateLimited, .quotaExceeded, .serviceUnavailable,
                .cancelled, .transport:
            self
        }
    }

    /// 把 `retry-after` 標頭的原始值轉成等待時間
    ///
    /// - Parameter rawValue: `retry-after` 標頭的原始值，沒有標頭時為 nil
    /// - Returns: 標頭是純 ASCII 數字時為等待的秒數；其餘情況為 nil，包含空字串與超出 `Int` 範圍的數字
    package static func retryDelay(from rawValue: String?) -> Duration? {
        guard let rawValue else {
            return nil
        }
        // 不能直接用 `Int(_:)` 判斷，它會接受 "+5" 與 "-1"；也不能用 `Character.isNumber`，它會接受全形數字
        let isASCIIDigits = rawValue.unicodeScalars.allSatisfy { ("0"..."9").contains($0) }
        guard isASCIIDigits, let seconds = Int(rawValue) else {
            return nil
        }
        return .seconds(seconds)
    }

    /// 以指定的語言給出這個錯誤的說明，內容與 `errorDescription` 相同，只是語言由呼叫端指定
    ///
    /// - Parameter localization: 語言資料夾的名稱，不含 `.lproj`，例如 `en`、`zh-Hant`
    /// - Returns: 指定語言的說明；沒有該語言的資料夾時，改用 `LKAICore` 資源預設的查詢結果
    /// - Note: 公開的 `errorDescription` 的語言跟隨 App；需要自己決定語言的呼叫端改用這個方法
    package func errorDescription(localization: String) -> String {
        LKAILocalization.string(forKey: localizationKey, in: .module, localization: localization)
    }
}

// MARK: - LocalizedError

extension LKAIError: LocalizedError {

    /// 顯示給使用者的錯誤說明：每種錯誤一則通用訊息，不含供應商訊息、拒答原因、`URLError` 的文字或 API 金鑰
    ///
    /// - Note: 語言跟隨 App 支援的語言；App 的語言不是 `en`、`zh-Hant` 時用英文
    public var errorDescription: String? {
        String(localized: String.LocalizationValue(localizationKey), bundle: .module)
    }
}
