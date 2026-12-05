//
//  LKOpenAICodexClient.swift
//  LKAIOpenAI
//
//  Created by Leo Ho on 2026/12/05.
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
/// - Note: access token 與帳號 ID 不會出現在 `description`、`debugDescription`、
///   `dump(_:)` 與回報的錯誤裡
package struct LKOpenAICodexClient: Sendable {

    // MARK: - Properties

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

    /// 目前不辨識 Codex 的錯誤格式，一律回傳 nil，改用共同流程依狀態碼的預設分類
    ///
    /// - Parameters:
    ///   - statusCode: 回應的 HTTP 狀態碼，這裡不使用
    ///   - headers: 回應標頭，這裡不使用
    ///   - body: 已讀完的錯誤內容，這裡不使用，所以不會出現在回報的錯誤裡
    /// - Returns: 固定為 nil
    package func httpError(statusCode: Int, headers: [String: String], body: String) -> LKAIError? {
        nil
    }

    /// 建立 `LKOpenAIStreamState`，由它處理這條串流的 SSE 事件
    ///
    /// - Returns: 還沒有收到任何事件的 `LKOpenAIStreamState`
    package func makeEventMapper() -> any LKAIServerSentEventMapping {
        LKOpenAIStreamState()
    }
}
