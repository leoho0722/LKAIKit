//
//  LKOpenAICodexClientTests.swift
//  LKAIOpenAITests
//
//  Created by Leo Ho on 2026/12/5.
//

import Foundation
import LKAICore
import LKAITestSupport
import Testing

@testable import LKAIOpenAI

/// `LKOpenAICodexClient` 的單元測試，以 `LKAIMockHTTPClient` 記錄送出的請求，不連網，access token 都是規格中的假資料
struct LKOpenAICodexClientTests {

    // spectra-scenario: codex-provider / Send a request with a system prompt
    /// 驗證送出有系統指示的請求時，串流與非串流呼叫都只記錄到一個對 Codex 端點的 POST，
    /// 帶齊授權與內容類型標頭，沒有其他標頭，內容與規格一致
    ///
    /// - Parameter mode: 呼叫方式，串流或非串流
    /// - Note: 內容以 JSON 值比對，不在意鍵的順序
    /// - Note: `NSDictionary` 比對會把 `1` 當成 `true`，
    ///   所以 `stream` 與 `store` 另外用 `JSONDecoder` 確認是 JSON 布林
    /// - Note: access token `codex-test-token` 讀不出帳號 ID，所以請求沒有 `chatgpt-account-id`
    /// - Note: 標頭名稱不分大小寫，所以「沒有其他標頭」以小寫的名稱集合比對
    @Test(.timeLimit(.minutes(1)), arguments: LKAIChatClientProtocolTestSupport.CallMode.allCases)
    func stream與invoke_有系統指示的請求_只送出一個符合Codex端點的POST請求(
        mode: LKAIChatClientProtocolTestSupport.CallMode
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient()
        mock.finish()
        let client = LKOpenAICodexClient(accessToken: "codex-test-token", httpClient: mock)
        let request = LKAIChatRequest(
            model: "gpt-6-luna",
            messages: [LKAIMessage(role: .user, text: "Hi")],
            systemPrompt: "Be brief.",
            maxOutputTokens: 1024
        )
        let excludedHeaders = [
            "chatgpt-account-id",
            "originator",
            "version",
            "session-id",
            "OpenAI-Beta",
        ]
        let expectedBody = try LKAITestJSON.jsonObject(from: #"{"model":"gpt-6-luna","instructions":"Be brief.","input":[{"role":"user","content":"Hi"}],"max_output_tokens":1024,"stream":true,"store":false}"#)

        // When
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: request,
            mode: mode
        )

        // Then
        let recordedRequests = mock.requests
        let recorded = try #require(recordedRequests.first)
        let recordedHeaders = recorded.allHTTPHeaderFields ?? [:]
        let recordedHeaderNames = Set(recordedHeaders.keys.map { $0.lowercased() })
        #expect(recordedRequests.count == 1)
        #expect(recorded.httpMethod == "POST")
        #expect(recorded.url?.absoluteString == "https://chatgpt.com/backend-api/codex/responses")
        #expect(recorded.value(forHTTPHeaderField: "Authorization") == "Bearer codex-test-token")
        #expect(recorded.value(forHTTPHeaderField: "content-type") == "application/json")
        for name in excludedHeaders {
            let header = recorded.value(forHTTPHeaderField: name)
            #expect(header == nil, "The header \(name) must be absent")
        }
        #expect(recordedHeaderNames == ["authorization", "content-type"])

        let recordedData = try #require(recorded.httpBody)
        let recordedBody = try LKAITestJSON.jsonObject(from: recordedData)
        let recordedStreamFlag = try LKAITestJSON.booleanField("stream", in: recordedData)
        let recordedStoreFlag = try LKAITestJSON.booleanField("store", in: recordedData)
        #expect(recordedBody == expectedBody)
        #expect(recordedStreamFlag)
        #expect(!recordedStoreFlag)
    }

    // spectra-scenario: codex-provider / Send the conversation without a system prompt
    /// 驗證請求沒有系統指示、有多則訊息時，只記錄到一個請求，內容沒有 `instructions` 這個鍵，
    /// `input` 依序放入每一則的角色與文字，輸出上限照原樣送出，`store` 是 JSON 布林 `false`
    ///
    /// - Note: `store` 另外用 `JSONDecoder` 確認是 JSON 布林，不是 `0` 或 `1`
    @Test(.timeLimit(.minutes(1)))
    func stream_沒有系統指示的多則訊息請求_內容沒有instructions鍵且input依序放入() async throws {
        // Given
        let mock = LKAIMockHTTPClient()
        mock.finish()
        let client = LKOpenAICodexClient(accessToken: "codex-test-token", httpClient: mock)
        let request = LKAIChatRequest(
            model: "gpt-6-luna",
            messages: [
                LKAIMessage(role: .user, text: "Hi"),
                LKAIMessage(role: .assistant, text: "Hello!"),
                LKAIMessage(role: .user, text: "How are you?"),
            ],
            maxOutputTokens: 8
        )
        let expectedInput = try LKAITestJSON.jsonFragment(from: #"[{"role":"user","content":"Hi"},{"role":"assistant","content":"Hello!"},{"role":"user","content":"How are you?"}]"#)

        // When
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: request,
            mode: .stream
        )

        // Then
        let recordedRequests = mock.requests
        let recorded = try #require(recordedRequests.first)
        #expect(recordedRequests.count == 1)

        let recordedData = try #require(recorded.httpBody)
        let recordedBody = try LKAITestJSON.jsonObject(from: recordedData)
        let recordedStoreFlag = try LKAITestJSON.booleanField("store", in: recordedData)
        #expect(recordedBody["instructions"] == nil)
        #expect(recordedBody["input"] as? NSObject == expectedInput)
        #expect(recordedBody["max_output_tokens"] as? Int == 8)
        #expect(!recordedStoreFlag)
    }

    // spectra-scenario: codex-provider / Send the effort level in the reasoning configuration
    // spectra-scenario: codex-provider / Send the effort level in the reasoning configuration / effort levels
    /// 驗證每一個範例的 effort 等級送出預期的 `reasoning`，沒有 effort 等級時內容沒有 `reasoning` 這個鍵，
    /// 而且 `store` 一律是 JSON 布林 `false`
    ///
    /// - Parameter testCase: 一列範例：請求指定的 effort 等級（nil 表示沒有指定），以及預期的 `reasoning`
    /// - Note: 預期值寫成規格範例表中的 JSON 字面值，不用 `rawValue` 或受測程式的對應產生
    /// - Note: `reasoning` 以 JSON 值整個比對，多出其他欄位或沒有這個鍵都會失敗；
    ///   預期沒有 `reasoning` 時，內容有這個鍵也會失敗
    /// - Note: `store` 另外用 `JSONDecoder` 確認是 JSON 布林，不是 `0` 或 `1`
    @Test(
        .timeLimit(.minutes(1)),
        arguments: [
            EffortCase(effort: .noReasoning, expectedReasoning: #"{"effort":"none"}"#),
            EffortCase(effort: .low, expectedReasoning: #"{"effort":"low"}"#),
            EffortCase(effort: .max, expectedReasoning: #"{"effort":"max"}"#),
            EffortCase(effort: nil, expectedReasoning: nil),
        ] as [EffortCase]
    )
    func stream_各種effort等級_送出預期的reasoning欄位且store為false(
        testCase: EffortCase
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient()
        mock.finish()
        let client = LKOpenAICodexClient(accessToken: "codex-test-token", httpClient: mock)
        let request = LKAIChatRequest(
            model: "gpt-6-luna",
            messages: [LKAIMessage(role: .user, text: "Hi")],
            maxOutputTokens: 1024,
            effort: testCase.effort
        )
        let expectedReasoning = try testCase.expectedReasoning.map {
            try LKAITestJSON.jsonFragment(from: $0)
        }

        // When
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: request,
            mode: .stream
        )

        // Then
        let recorded = try #require(mock.requests.first)
        let recordedData = try #require(recorded.httpBody)
        let recordedBody = try LKAITestJSON.jsonObject(from: recordedData)
        let recordedStoreFlag = try LKAITestJSON.booleanField("store", in: recordedData)
        #expect(recordedBody["reasoning"] as? NSObject == expectedReasoning)
        #expect(!recordedStoreFlag)
    }

    // spectra-scenario: codex-provider / Send the account ID read from the access token
    // spectra-scenario: codex-provider / Send the account ID read from the access token / account ID header
    /// 驗證每一種 access token 都只記錄到一個請求，請求的 `chatgpt-account-id` 標頭是預期的帳號 ID，讀不出帳號 ID 時沒有這個標頭
    ///
    /// - Parameter testCase: 一列範例：access token，以及預期的 `chatgpt-account-id` 標頭
    /// - Note: 預期的帳號 ID 寫成規格表中的字面值，不用 `LKOpenAICodexAccessToken` 讀出來比對
    @Test(
        .timeLimit(.minutes(1)),
        arguments: [
            AccountIDCase(
                token: LKOpenAICodexClientTestSupport.accessTokenWithAccountID,
                expectedAccountID: "acct-test-123"
            ),
            AccountIDCase(
                token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln",
                expectedAccountID: nil
            ),
            AccountIDCase(token: "codex-test-token", expectedAccountID: nil),
        ] as [AccountIDCase]
    )
    func stream_各種access_token_chatgpt_account_id標頭符合預期(
        testCase: AccountIDCase
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient()
        mock.finish()
        let client = LKOpenAICodexClient(accessToken: testCase.token, httpClient: mock)

        // When
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKOpenAICodexClientTestSupport.validRequest,
            mode: .stream
        )

        // Then
        let recordedRequests = mock.requests
        let recorded = try #require(recordedRequests.first)
        let accountIDHeader = recorded.value(forHTTPHeaderField: "chatgpt-account-id")
        #expect(recordedRequests.count == 1)
        #expect(accountIDHeader == testCase.expectedAccountID)
    }

    // spectra-scenario: codex-provider / Describe a configured client
    /// 驗證已設定帶帳號 ID 的 access token 的 client，`String(describing:)` 與
    /// `String(reflecting:)` 的文字都是 `LKOpenAICodexClient()`，`Mirror` 沒有子項目，
    /// 三種描述都不含 token 與帳號 ID
    ///
    /// - Note: 先確認描述是固定文字，下面「不含 token 與帳號 ID」的檢查才不會因為描述是空字串而空過
    @Test
    func description_已設定帶帳號ID的token_三種描述不含token與帳號ID() {
        // Given
        let accessToken = LKOpenAICodexClientTestSupport.accessTokenWithAccountID
        let client = LKOpenAICodexClientTestSupport.makeClient(
            accessToken: accessToken,
            events: []
        )
        var dumpedText = ""

        // When
        let describedText = String(describing: client)
        let reflectedText = String(reflecting: client)
        dump(client, to: &dumpedText)
        let mirror = Mirror(reflecting: client)

        // Then
        #expect(describedText == "LKOpenAICodexClient()")
        #expect(reflectedText == "LKOpenAICodexClient()")
        #expect(mirror.children.isEmpty)
        #expect(!describedText.contains(accessToken))
        #expect(!describedText.contains("acct-test-123"))
        #expect(!reflectedText.contains(accessToken))
        #expect(!reflectedText.contains("acct-test-123"))
        #expect(!dumpedText.contains(accessToken))
        #expect(!dumpedText.contains("acct-test-123"))
    }

    // spectra-scenario: codex-provider / Describe a configured client
    /// 驗證 HTTP 401 回應造成的錯誤，即使回應內容帶著 access token，
    /// 用 `String(describing:)` 與 `String(reflecting:)` 產生的文字都不含 access token
    ///
    /// - Parameter mode: 呼叫方式，串流或非串流
    /// - Note: 只檢查描述不含 access token，不比對是哪一種錯誤，錯誤的分類由 `httpError` 與預設分類決定
    @Test(.timeLimit(.minutes(1)), arguments: LKAIChatClientProtocolTestSupport.CallMode.allCases)
    func stream與invoke_HTTP401回應_錯誤描述不含token(
        mode: LKAIChatClientProtocolTestSupport.CallMode
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient(
            statusCode: 401,
            headers: ["content-type": "application/json"]
        )
        mock.yield(#"{"detail":"Could not parse your authentication token: codex-secret-123."}"#)
        mock.finish()
        let client = LKOpenAICodexClient(accessToken: "codex-secret-123", httpClient: mock)

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKOpenAICodexClientTestSupport.validRequest,
            mode: mode
        )

        // Then
        let error = try #require(actualError)
        #expect(!String(describing: error).contains("codex-secret-123"))
        #expect(!String(reflecting: error).contains("codex-secret-123"))
    }
}

// MARK: - Nested Types

extension LKOpenAICodexClientTests {

    /// 「account ID header」範例表的一列：access token，以及預期的 `chatgpt-account-id` 標頭
    struct AccountIDCase {

        /// 建立 client 時傳入的 access token
        let token: String

        /// 預期的 `chatgpt-account-id` 標頭；nil 表示請求不帶這個標頭
        let expectedAccountID: String?
    }

    /// effort 範例表的一列：請求指定的 effort 等級，以及預期送出的 `reasoning`
    struct EffortCase: Sendable {

        /// 請求指定的 effort 等級；nil 表示請求沒有指定
        let effort: LKAIEffort?

        /// 預期的 `reasoning`，寫成規格範例表中的 JSON 文字；nil 表示內容沒有 `reasoning` 這個鍵
        let expectedReasoning: String?
    }
}
