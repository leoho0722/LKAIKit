//
//  LKGeminiClient.swift
//  LKAIGemini
//
//  Created by Leo Ho on 2026/11/22.
//

import Foundation
import LKAICore

/// 以 Google Gemini 模型回答對話的 client，App 以 API 金鑰與 `URLSession` 建立，存成 `any LKAIChatClientProtocol` 使用
///
/// - Note: API 金鑰由 App 保管，不會出現在 `description`、`debugDescription`、`dump(_:)` 與回報的錯誤裡
/// - Note: 端點固定為 Gemini 官方的 Interactions API v1
/// - Note: 非串流呼叫也以 `stream: true` 送出，由 `LKAICore` 的預設實作彙整成完整回答
/// - Note: 回應保存預設關閉，由 App 建立 client 時用 `shouldStoreResponses` 開啟；Gemini 的 `store` 預設是開啟，所以每次都明確送出
/// - Note: `refused` 的 detail 是 Gemini 回報的被擋下代碼，例如 `safety`，不含 Gemini 的 `message`，
///   因為 `message` 可能描述使用者的輸入
public struct LKGeminiClient: Sendable {

    // MARK: - Properties

    /// App 保管的 Gemini API 金鑰，原始值只在組請求時讀取、放進請求標頭，不出現在任何描述裡
    private let apiKey: LKAIAPIKey

    /// 實際送出請求的 HTTP client，測試時換成不連網的替身；共同流程從這裡取用
    package let httpClient: any LKAIHTTPClientProtocol

    /// 是否讓 Gemini 保存回應，預設為 false
    private let shouldStoreResponses: Bool

    // MARK: - Init

    /// 以 API 金鑰與 `URLSession` 建立 client
    ///
    /// - Parameters:
    ///   - apiKey: App 保管的 Gemini API 金鑰
    ///   - urlSession: 實際送出請求的 `URLSession`，逾時與連線設定由 App 決定
    ///   - shouldStoreResponses: 是否讓 Gemini 保存回應，預設為不保存
    public init(
        apiKey: String,
        urlSession: URLSession,
        shouldStoreResponses: Bool = false
    ) {
        self.init(
            apiKey: apiKey,
            httpClient: LKAIHTTPClient(session: urlSession),
            shouldStoreResponses: shouldStoreResponses
        )
    }

    /// 以指定的 HTTP client 建立 client，給測試注入不連網的替身
    ///
    /// - Parameters:
    ///   - apiKey: Gemini API 金鑰
    ///   - httpClient: 實際送出請求的 HTTP client
    ///   - shouldStoreResponses: 是否讓 Gemini 保存回應，預設為不保存
    package init(
        apiKey: String,
        httpClient: any LKAIHTTPClientProtocol,
        shouldStoreResponses: Bool = false
    ) {
        self.apiKey = LKAIAPIKey(apiKey)
        self.httpClient = httpClient
        self.shouldStoreResponses = shouldStoreResponses
    }
}

// MARK: - CustomDebugStringConvertible

extension LKGeminiClient: CustomDebugStringConvertible {

    /// 除錯用的描述，內容與 `description` 相同，只有型別名與保存設定，沒有金鑰
    public var debugDescription: String {
        description
    }
}

// MARK: - CustomReflectable

extension LKGeminiClient: CustomReflectable {

    /// `dump(_:)` 與 Mirror 看到的內容，只放保存設定，讓金鑰與 HTTP client 不會被印出來
    public var customMirror: Mirror {
        Mirror(
            self,
            children: ["shouldStoreResponses": shouldStoreResponses],
            displayStyle: .struct
        )
    }
}

// MARK: - CustomStringConvertible

extension LKGeminiClient: CustomStringConvertible {

    /// 描述只有型別名與保存設定，刻意不含金鑰，免得 App 記錄 client 時把金鑰寫進 log
    public var description: String {
        "LKGeminiClient(shouldStoreResponses: \(shouldStoreResponses))"
    }
}

// MARK: - LKAIChatClientProtocol

extension LKGeminiClient: LKAIChatClientProtocol {

    /// 交給共同流程檢查請求、送出到 Interactions API，並把回應的 SSE 事件對應成串流事件交出
    ///
    /// - Parameter request: 要送出的對話請求
    /// - Returns: 依序交出事件的串流；請求在呼叫這個方法時就送出，不必等到迭代
    /// - Note: 請求不合法時，迭代串流會以 `invalidRequest` 失敗，而且不送出網路請求
    /// - Note: 釋放串流才會取消請求；只用 `break` 離開迴圈而仍持有串流時，請求會繼續進行並計費
    public func stream(_ request: LKAIChatRequest) -> LKAIChatStream {
        makeStream(for: request)
    }
}

// MARK: - LKAIServerSentEventChatStreaming

extension LKGeminiClient: LKAIServerSentEventChatStreaming {

    /// 交給共同流程遮蔽錯誤文字的憑證，就是建立時收到的 API 金鑰
    package var credential: LKAIAPIKey {
        apiKey
    }

    /// 組出送往 Interactions API 的 POST 請求，帶金鑰與內容類型標頭
    ///
    /// - Parameter request: 要送出的對話請求
    /// - Returns: POST 請求，內容是 JSON；標頭帶 `x-goog-api-key` 與 `content-type`
    /// - Throws: 端點網址無法建立，或請求內容無法編碼時丟出 `invalidRequest`
    /// - Note: 輸出上限照原樣送出，這裡不檢查也不調整；小於 1 的值已由 `validate()` 擋下
    package func makeURLRequest(for request: LKAIChatRequest) throws(LKAIError) -> URLRequest {
        guard let url = URL(
            string: "https://generativelanguage.googleapis.com/v1/interactions"
        ) else {
            throw .invalidRequest(message: "The Gemini endpoint URL is invalid")
        }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue(apiKey.unredactedValue, forHTTPHeaderField: "x-goog-api-key")
        urlRequest.setValue("application/json", forHTTPHeaderField: "content-type")
        urlRequest.httpBody = try encodeBody(for: request)
        return urlRequest
    }

    /// 依 Gemini 的兩種錯誤格式分類非 2xx 的回應，先試 Interactions 格式，再試 Google 通用格式
    ///
    /// - Parameters:
    ///   - statusCode: 回應的 HTTP 狀態碼，用來判斷是不是預設分類歸為無效請求的狀態碼
    ///   - headers: 回應標頭，這裡不使用
    ///   - body: Gemini 的錯誤 JSON，格式見 `LKGeminiErrorBody` 與 `LKGeminiGoogleErrorBody`
    /// - Returns: 對應的錯誤；內容解析不了，或規則都不符合時為 nil，改用預設分類
    /// - Note: Interactions 格式依序套用：被擋下的代碼為拒答、額度代碼為額度用完、
    ///   預設分類歸為無效請求的狀態碼為帶訊息的無效請求
    /// - Note: Google 通用格式的外層可以是物件或陣列，依序套用：`details` 有 `API_KEY_INVALID` 的是金鑰無效、
    ///   預設分類歸為無效請求的狀態碼為帶訊息的無效請求
    /// - Note: 額度用完不讀 `retry-after`；走預設分類的 429 限流與 5xx 服務不可用，才由共同流程讀它
    package func httpError(statusCode: Int, headers: [String: String], body: String) -> LKAIError? {
        if let interactionsBody = LKGeminiErrorBody(text: body) {
            return interactionsBody.error.httpError(statusCode: statusCode)
        }
        return LKGeminiGoogleErrorBody(text: body)?.httpError(statusCode: statusCode)
    }

    /// 建立 `LKGeminiStreamState`，由它處理這條串流的 SSE 事件
    ///
    /// - Returns: 還沒有收到任何事件的 `LKGeminiStreamState`
    package func makeEventMapper() -> any LKAIServerSentEventMapping {
        LKGeminiStreamState()
    }
}

// MARK: - Private Method

private extension LKGeminiClient {

    /// 把對話請求與保存設定編碼成 Interactions API 的 JSON 內容
    ///
    /// - Parameter request: 要送出的對話請求
    /// - Returns: JSON 編碼後的內容
    /// - Throws: 編碼失敗時丟出 `invalidRequest`
    func encodeBody(for request: LKAIChatRequest) throws(LKAIError) -> Data {
        let body = LKGeminiInteractionsRequestBody(
            request: request,
            shouldStoreResponses: shouldStoreResponses
        )
        do {
            return try JSONEncoder().encode(body)
        } catch {
            throw .invalidRequest(message: "The request body could not be encoded")
        }
    }
}
