//
//  LKOpenAICodexClientTestSupport.swift
//  LKAIOpenAITests
//
//  Created by Leo Ho on 2026/12/05.
//

import LKAICore
import LKAITestSupport

@testable import LKAIOpenAI

/// `LKOpenAICodexClient` 的測試共用固定資料與 helper：合法請求、帶帳號 ID 的 access token，以及以 SSE 事件建立 client 的 helper
enum LKOpenAICodexClientTestSupport {

    // MARK: - Properties

    /// 共用的合法請求：模型、一則使用者訊息與輸出上限，沒有系統指示；內容與各測試要驗證的行為無關
    static let validRequest = LKAIChatRequest(
        model: "gpt-6-luna",
        messages: [LKAIMessage(role: .user, text: "Hi")],
        maxOutputTokens: 1024
    )

    /// 規格「Access token claims」範例表中帶帳號 ID 的 access token，帳號 ID 是 `acct-test-123`
    ///
    /// - Note: payload 是
    ///   `{"exp":4102444800,"https://api.openai.com/auth":{"chatgpt_account_id":"acct-test-123"}}`
    static let accessTokenWithAccountID = "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDAsImh0dHBzOi8vYXBpLm9wZW5haS5jb20vYXV0aCI6eyJjaGF0Z3B0X2FjY291bnRfaWQiOiJhY2N0LXRlc3QtMTIzIn19.c2ln"
}

// MARK: - Internal Method

extension LKOpenAICodexClientTestSupport {

    /// 建立一個用固定 SSE 事件回應的 client：替身以 `LKAIMockHTTPClient.replaying(_:)` 建立，把事件分框後逐行推送並結束
    ///
    /// - Parameters:
    ///   - accessToken: client 使用的 access token；預設是讀不出帳號 ID 的固定值 `codex-test-token`
    ///   - events: 依序送出的 SSE 事件
    /// - Returns: 使用指定 access token 的 client
    /// - Note: 替身只能被請求一次，第二次請求會記錄測試失敗
    static func makeClient(
        accessToken: String = "codex-test-token",
        events: [LKAIServerSentEvent]
    ) -> LKOpenAICodexClient {
        LKOpenAICodexClient(
            accessToken: accessToken,
            httpClient: LKAIMockHTTPClient.replaying(events)
        )
    }
}
