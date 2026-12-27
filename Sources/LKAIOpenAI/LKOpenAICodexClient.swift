//
//  LKOpenAICodexClient.swift
//  LKAIOpenAI
//
//  Created by Leo Ho on 2026/12/5.
//

import Foundation
import LKAICore

/// 以 ChatGPT 登入的 access token 授權，對 Codex 的 Responses 端點送出對話請求的 client，只給同一個 package 的 `lkai` 使用
///
/// - Note: 存取層級最高是 `package`，沒有任何 `public` 成員：同一個 package 的 `lkai` 建立，
///   存成 `any LKAIChatClientProtocol` 使用，依賴 `LKAIKit` 的 App 看不到這個型別
/// - Note: 以從 ChatGPT 登入取得的 access token 授權，不是 OpenAI 的 API 金鑰，由呼叫端提供
/// - Note: 只使用 access token：不讀 refresh token、不更新 token、不寫任何檔案，
///   也不檢查到期時間，過期的 token 由服務回 401
/// - Note: 端點固定為 Codex 的 backend-api，沒有公開文件，OpenAI 可能修改或封鎖
/// - Note: 請求不帶 Codex CLI 的身分標頭；讀得到帳號 ID 時才帶 `chatgpt-account-id`
/// - Note: 非串流呼叫也以 `stream: true` 送出，由 `LKAICore` 的預設實作彙整成完整回答；
///   回應保存固定關閉
/// - Note: 串流中的 `error` 事件與 `response.failed` 沿用 OpenAI 的規則，只有一個例外：
///   `code` 為 `usage_not_included` 時回報帶代碼與說明的無效請求，和 HTTP 路徑一致
/// - Note: access token 與帳號 ID 不會出現在 `description`、`debugDescription` 與 `dump(_:)`；
///   回報的錯誤由共同流程遮蔽 access token，401 的錯誤不保留服務的文字，所以也不含帳號 ID
package struct LKOpenAICodexClient: Sendable {

    // MARK: - Properties

    /// 方案不含 Codex 的代碼，HTTP 429 放在 `error.type`，串流放在 `code`
    private let planExcludesCodexCode = "usage_not_included"

    /// 從 ChatGPT 登入取得的 access token，原始值只在組請求時讀取、放進請求標頭，不出現在任何描述裡
    private let accessToken: LKAIAPIKey

    /// 從 access token 讀出的 ChatGPT 帳號 ID；讀不到時為 nil，請求就不帶 `chatgpt-account-id` 標頭
    private let accountID: String?

    /// 實際送出請求的 HTTP client，測試時換成不連網的替身；共同流程從這裡取用
    package let httpClient: any LKAIHTTPClientProtocol

    // MARK: - Init

    /// 以 access token 與 `URLSession` 建立 client
    ///
    /// - Parameters:
    ///   - accessToken: 從 ChatGPT 登入取得的 access token
    ///   - urlSession: 實際送出請求的 `URLSession`，逾時與連線設定由呼叫端決定
    package init(accessToken: String, urlSession: URLSession) {
        self.init(accessToken: accessToken, httpClient: LKAIHTTPClient(session: urlSession))
    }

    /// 以指定的 HTTP client 建立 client，給測試注入不連網的替身
    ///
    /// - Parameters:
    ///   - accessToken: 從 ChatGPT 登入取得的 access token
    ///   - httpClient: 實際送出請求的 HTTP client
    /// - Note: 在這裡就讀出帳號 ID 並保存，token 本身以 `LKAIAPIKey` 保存
    package init(accessToken: String, httpClient: any LKAIHTTPClientProtocol) {
        let token = LKAIAPIKey(accessToken)
        self.accessToken = token
        self.accountID = LKOpenAICodexAccessToken(token).accountID
        self.httpClient = httpClient
    }
}

// MARK: - CustomDebugStringConvertible

extension LKOpenAICodexClient: CustomDebugStringConvertible {

    /// 除錯用的描述，內容與 `description` 相同，固定是 `LKOpenAICodexClient()`
    package var debugDescription: String {
        description
    }
}

// MARK: - CustomReflectable

extension LKOpenAICodexClient: CustomReflectable {

    /// `dump(_:)` 與 Mirror 看到的內容，沒有任何子項目，access token 與帳號 ID 不會被印出來
    package var customMirror: Mirror {
        Mirror(self, children: [], displayStyle: .struct)
    }
}

// MARK: - CustomStringConvertible

extension LKOpenAICodexClient: CustomStringConvertible {

    /// 描述固定是 `LKOpenAICodexClient()`，刻意不含 access token 與帳號 ID，免得它們被寫進 log
    package var description: String {
        "LKOpenAICodexClient()"
    }
}

// MARK: - LKAIChatClientProtocol

extension LKOpenAICodexClient: LKAIChatClientProtocol {

    /// 交給共同流程檢查請求、送出到 Codex 的 Responses 端點，並把回應的 SSE 事件對應成串流事件交出
    ///
    /// - Parameter request: 要送出的對話請求
    /// - Returns: 依序交出事件的串流；請求在呼叫這個方法時就送出，不必等到迭代
    /// - Note: 請求不合法時，迭代串流會以 `invalidRequest` 失敗，而且不送出網路請求
    /// - Note: 釋放串流才會取消請求；只用 `break` 離開迴圈而仍持有串流時，請求會繼續進行
    package func stream(_ request: LKAIChatRequest) -> LKAIChatStream {
        makeStream(for: request)
    }
}

// MARK: - LKAIServerSentEventChatStreaming

extension LKOpenAICodexClient: LKAIServerSentEventChatStreaming {

    /// 交給共同流程遮蔽錯誤文字的憑證，就是建立時收到的 access token
    package var credential: LKAIAPIKey {
        accessToken
    }

    /// 組出送往 Codex 的 Responses 端點的 POST 請求，帶 access token 與內容類型標頭，讀得到帳號 ID 時再帶帳號 ID 標頭
    ///
    /// - Parameter request: 要送出的對話請求
    /// - Returns: POST 請求，內容是 JSON；標頭帶 `Authorization` 與 `content-type`，
    ///   讀得到帳號 ID 時再帶 `chatgpt-account-id`
    /// - Throws: 端點網址無法建立，或請求內容無法編碼時丟出 `invalidRequest`
    /// - Note: 不帶 `originator`、`version`、`session-id`、`OpenAI-Beta`，也不自訂 `User-Agent`
    /// - Note: 回應保存固定關閉，內容的 `store` 一律是 `false`
    package func makeURLRequest(for request: LKAIChatRequest) throws(LKAIError) -> URLRequest {
        guard let url = URL(string: "https://chatgpt.com/backend-api/codex/responses") else {
            throw .invalidRequest(message: "The Codex endpoint URL is invalid")
        }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue(
            "Bearer \(accessToken.unredactedValue)",
            forHTTPHeaderField: "Authorization"
        )
        urlRequest.setValue("application/json", forHTTPHeaderField: "content-type")
        if let accountID {
            urlRequest.setValue(accountID, forHTTPHeaderField: "chatgpt-account-id")
        }
        urlRequest.httpBody = try LKOpenAIResponsesRequestBody.encodedData(
            for: request,
            shouldStoreResponses: false
        )
        return urlRequest
    }

    /// 依方案用量、OpenAI 格式、只有 `detail` 的格式，依序分類非 2xx 的回應；都不符合時回傳 nil
    ///
    /// - Parameters:
    ///   - statusCode: 回應的 HTTP 狀態碼，用來判斷是不是預設分類歸為無效請求的狀態碼
    ///   - headers: 回應標頭，這裡不使用
    ///   - body: 已讀完的錯誤內容，OpenAI 格式（`LKOpenAIErrorBody`）
    ///     或只有 `detail` 的格式（`LKOpenAICodexErrorBody`）
    /// - Returns: 依下列五步，第一個符合的結果；都不符合時為 nil，改用共同流程的預設分類
    /// - Note: 第一步：OpenAI 格式，而且 `error.type` 是 `usage_limit_reached` 時
    ///   回報額度用完，是 `usage_not_included`（方案不含 Codex）時回報帶代碼與說明的無效請求；
    ///   401 不套用後者，因為 401 的內容不保留
    /// - Note: 第二步：OpenAI 格式，交給 `LKOpenAIErrorBody.Detail.httpError(statusCode:)`，
    ///   結果不是 nil 就用它；同時帶 `detail` 與 `error` 的 400 在這一步成為帶 `error.message` 的無效請求
    /// - Note: 第三步：帶 `detail` 的 JSON 物件，`detail` 是字串，或是每一項都有字串 `msg` 的非空清單
    ///   （FastAPI 驗證錯誤的格式），而且狀態碼是預設分類歸為無效請求的狀態碼，
    ///   回報帶 `detail` 文字的無效請求；清單的文字見 `LKOpenAICodexErrorBody`；
    ///   判斷交給 `LKAIError.defaultInvalidRequest(httpStatusCode:message:)`
    /// - Note: 第三步的 `detail` 也可以是帶字串 `code` 的物件，這時 402、403 也回報帶代碼的無效請求，
    ///   因為預設分類的額度用完與沒有權限不帶文字，使用者看不到代碼
    /// - Note: 第四步：402、403 而且 `error.code` 不是空白，回報帶代碼的無效請求，有 `error.message` 時加上說明；
    ///   `detail` 與 `error` 都有代碼時，第三步先用 `detail` 的，和 Codex CLI 的順序相同
    /// - Note: 第五步：其餘回傳 nil，所以 401、沒有代碼的 402 與 403、429 限流、5xx 與內容不是 JSON 的回應走預設分類
    /// - Note: 方案用量回報額度用完而不是限流：用量視窗長達數天，重試沒有意義，所以不讀 `retry-after`
    /// - Note: 401 的內容不保留，預設分類的 `invalidAPIKey` 沒有訊息，錯誤裡不會有 access token
    package func httpError(statusCode: Int, headers: [String: String], body: String) -> LKAIError? {
        let openAIError = LKOpenAIErrorBody(text: body)?.error
        if let openAIError {
            switch openAIError.type {
            case "usage_limit_reached":
                return .quotaExceeded

            case planExcludesCodexCode where statusCode != 401:
                return .invalidRequest(
                    message: openAIError.message(labeledWith: planExcludesCodexCode)
                )

            default:
                break
            }
            if let error = openAIError.httpError(statusCode: statusCode) {
                return error
            }
        }
        let isDefaultErrorWithoutText = statusCode == 402 || statusCode == 403
        switch LKOpenAICodexErrorBody(text: body)?.detail {
        case .code(let code) where isDefaultErrorWithoutText:
            return .invalidRequest(message: code)

        case .code(let message), .text(let message):
            if let error = LKAIError.defaultInvalidRequest(
                httpStatusCode: statusCode,
                message: message
            ) {
                return error
            }

        case nil:
            break
        }
        guard isDefaultErrorWithoutText,
              let openAIError,
              let code = openAIError.code,
              code.contains(where: { !$0.isWhitespace }) else {
            return nil
        }
        return .invalidRequest(message: openAIError.message(labeledWith: code))
    }

    /// 建立 `LKOpenAIStreamState`，由它處理這條串流的 SSE 事件，`usage_not_included` 回報無效請求
    ///
    /// - Returns: 還沒有收到任何事件的 `LKOpenAIStreamState`，額外把 `usage_not_included` 當作無效請求的代碼
    /// - Note: Codex CLI 把串流終止錯誤的 `usage_not_included` 對應成方案不含 Codex，
    ///   這裡回報帶代碼與說明的無效請求，和 HTTP 路徑一致；`LKOpenAIClient` 不傳，行為不變
    /// - Note: `usage_limit_reached` 只出現在 HTTP 429，串流不處理，沿用 OpenAI 的規則
    package func makeEventMapper() -> any LKAIServerSentEventMapping {
        LKOpenAIStreamState(additionalInvalidRequestCodes: [planExcludesCodexCode])
    }
}
