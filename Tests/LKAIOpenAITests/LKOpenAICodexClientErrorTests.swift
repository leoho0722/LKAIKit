//
//  LKOpenAICodexClientErrorTests.swift
//  LKAIOpenAITests
//
//  Created by Leo Ho on 2026/12/5.
//

import Foundation
import LKAICore
import LKAITestSupport
import Testing

@testable import LKAIOpenAI

/// `LKOpenAICodexClient` 的錯誤對應測試，
/// 以 `LKAIMockHTTPClient` 回出各種錯誤回應、`error` 事件與 `response.failed` 事件，不連網
struct LKOpenAICodexClientErrorTests {

    // MARK: - Properties

    /// HTTP 錯誤回應的範例表，每一列是一種錯誤回應與它預期的錯誤，列的順序與規格「error responses」相同
    private static let errorResponseCases = [
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"detail":"Store must be set to false"}"#,
            expectedError: .invalidRequest(message: "Store must be set to false")
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"detail":"The 'gpt-0' model is not supported when using Codex with a ChatGPT account.","error":{"type":"invalid_request_error","code":"model_not_found","message":"The 'gpt-0' model is not supported when using Codex with a ChatGPT account.","subreason":"model_not_in_accessible_catalog"}}"#,
            expectedError: .invalidRequest(
                message: """
                    The 'gpt-0' model is not supported when using Codex \
                    with a ChatGPT account.
                    """
            )
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"error":{"message":"Invalid 'max_output_tokens': integer below minimum value. Expected a value >= 16, but got 8 instead.","type":"invalid_request_error","param":"max_output_tokens","code":"integer_below_min_value"}}"#,
            expectedError: .invalidRequest(
                message: """
                    Invalid 'max_output_tokens': integer below minimum value. \
                    Expected a value >= 16, but got 8 instead.
                    """
            )
        ),
        ErrorResponseCase(
            statusCode: 422,
            extraHeaders: [:],
            body: #"{"detail":[{"type":"missing","loc":["body","input"],"msg":"Field required","input":null}]}"#,
            expectedError: .invalidRequest(message: "body.input: Field required")
        ),
        ErrorResponseCase(
            statusCode: 422,
            extraHeaders: [:],
            body: #"{"detail":[{"loc":["body","input",0,"content"],"msg":"Field required"},{"loc":[],"msg":"Input should be a valid dictionary"}]}"#,
            expectedError: .invalidRequest(
                message: """
                    body.input.0.content: Field required; \
                    Input should be a valid dictionary
                    """
            )
        ),
        ErrorResponseCase(
            statusCode: 422,
            extraHeaders: [:],
            body: #"{"detail":[{"loc":["body","input"]}]}"#,
            expectedError: .invalidRequest(message: nil)
        ),
        ErrorResponseCase(
            statusCode: 401,
            extraHeaders: [:],
            body: #"{"detail":"Could not parse your authentication token. Please try signing in again."}"#,
            expectedError: .invalidAPIKey
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"detail":"Forbidden."}"#,
            expectedError: .permissionDenied
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: ["retry-after": "20"],
            body: #"{"error":{"type":"usage_limit_reached","message":"The usage limit has been reached","plan_type":"plus","resets_at":1797048172,"limit_window_minutes":10080}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"type":"usage_not_included","message":"Your plan does not include Codex."}}"#,
            expectedError: .invalidRequest(
                message: "usage_not_included: Your plan does not include Codex."
            )
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"message":"You exceeded your current quota.","type":"insufficient_quota","code":"insufficient_quota"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: ["retry-after": "20"],
            body: #"{"error":{"message":"Rate limit reached for requests","type":"requests","code":"rate_limit_exceeded"}}"#,
            expectedError: .rateLimited(retryAfter: .seconds(20))
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: ["retry-after": "20"],
            body: #"{"detail":"Too many requests."}"#,
            expectedError: .rateLimited(retryAfter: .seconds(20))
        ),
        ErrorResponseCase(
            statusCode: 503,
            extraHeaders: ["retry-after": "5"],
            body: #"{"detail":"Service unavailable."}"#,
            expectedError: .serviceUnavailable(statusCode: 503, retryAfter: .seconds(5))
        ),
        ErrorResponseCase(
            statusCode: 502,
            extraHeaders: [:],
            body: "<html>Bad Gateway</html>",
            expectedError: .serviceUnavailable(statusCode: 502, retryAfter: nil)
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: ["retry-after": "20"],
            body: #"{"error":{"type":"usage_not_included"}}"#,
            expectedError: .invalidRequest(message: "usage_not_included")
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"type":"usage_not_included","message":" "}}"#,
            expectedError: .invalidRequest(message: "usage_not_included")
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"detail":{"code":"invalid_workspace_selected"}}"#,
            expectedError: .invalidRequest(message: "invalid_workspace_selected")
        ),
        ErrorResponseCase(
            statusCode: 402,
            extraHeaders: [:],
            body: #"{"detail":{"code":"deactivated_workspace"}}"#,
            expectedError: .invalidRequest(message: "deactivated_workspace")
        ),
        ErrorResponseCase(
            statusCode: 404,
            extraHeaders: [:],
            body: #"{"detail":{"code":"page_not_found","retryable":false}}"#,
            expectedError: .invalidRequest(message: "page_not_found")
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"detail":{"reason":"unknown"}}"#,
            expectedError: .permissionDenied
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"detail":{"code":" "}}"#,
            expectedError: .permissionDenied
        ),
        ErrorResponseCase(
            statusCode: 401,
            extraHeaders: [:],
            body: #"{"detail":{"code":"token_expired"}}"#,
            expectedError: .invalidAPIKey
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: ["retry-after": "20"],
            body: #"{"detail":{"code":"too_many_requests"}}"#,
            expectedError: .rateLimited(retryAfter: .seconds(20))
        ),
        ErrorResponseCase(
            statusCode: 503,
            extraHeaders: ["retry-after": "5"],
            body: #"{"detail":{"code":"overloaded"}}"#,
            expectedError: .serviceUnavailable(statusCode: 503, retryAfter: .seconds(5))
        ),
        ErrorResponseCase(
            statusCode: 401,
            extraHeaders: [:],
            body: #"{"error":{"type":"usage_not_included","message":"Account acct-1 has no plan."}}"#,
            expectedError: .invalidAPIKey
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"type":"requests","code":"usage_not_included"}}"#,
            expectedError: .rateLimited(retryAfter: nil)
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"detail":{"code":"invalid_workspace_selected"},"error":{"message":"Forbidden."}}"#,
            expectedError: .invalidRequest(message: "invalid_workspace_selected")
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"error":{"message":null,"type":null,"code":"invalid_workspace_selected","param":null},"status":403}"#,
            expectedError: .invalidRequest(message: "invalid_workspace_selected")
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"error":{"code":"codex_workspace_access_denied","message":"Ask your administrator."}}"#,
            expectedError: .invalidRequest(
                message: "codex_workspace_access_denied: Ask your administrator."
            )
        ),
        ErrorResponseCase(
            statusCode: 402,
            extraHeaders: [:],
            body: #"{"error":{"code":"deactivated_workspace"}}"#,
            expectedError: .invalidRequest(message: "deactivated_workspace")
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"detail":"Forbidden.","error":{"code":"invalid_workspace_selected"}}"#,
            expectedError: .invalidRequest(message: "invalid_workspace_selected")
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"detail":{"code":"codex_workspace_access_denied"},"error":{"code":"invalid_workspace_selected"}}"#,
            expectedError: .invalidRequest(message: "codex_workspace_access_denied")
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"error":{"code":" ","message":"Forbidden."}}"#,
            expectedError: .permissionDenied
        ),
        ErrorResponseCase(
            statusCode: 402,
            extraHeaders: [:],
            body: #"{"error":{"code":"credit_balance_exhausted","message":"You have no credits remaining."}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"error":{"type":"usage_limit_reached","code":"workspace_limit"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"error":{"code":"cyber_policy","message":"Blocked."}}"#,
            expectedError: .refused(detail: "cyber_policy")
        ),
        ErrorResponseCase(
            statusCode: 401,
            extraHeaders: [:],
            body: #"{"error":{"code":"token_expired","message":"Account acct-1 must sign in again."}}"#,
            expectedError: .invalidAPIKey
        ),
    ] as [ErrorResponseCase]

    /// 錯誤內容回顯 access token 的範例表，列的順序與規格「echoed access tokens」相同
    private static let echoedTokenCases = [
        EchoedTokenCase(
            statusCode: 429,
            body: #"{"error":{"type":"usage_not_included","message":"Token test-secret-123 has no plan."}}"#,
            expectedMessage: "usage_not_included: Token [REDACTED] has no plan."
        ),
        EchoedTokenCase(
            statusCode: 403,
            body: #"{"detail":{"code":"denied_test-secret-123"}}"#,
            expectedMessage: "denied_[REDACTED]"
        ),
        EchoedTokenCase(
            statusCode: 403,
            body: #"{"error":{"code":"denied","message":"Token test-secret-123 is not allowed."}}"#,
            expectedMessage: "denied: Token [REDACTED] is not allowed."
        ),
    ] as [EchoedTokenCase]

    /// 串流中途錯誤事件的範例表，每一列是要推送的 `error` 或 `response.failed` 事件，以及預期的結果
    private static let streamErrorCases = [
        StreamErrorCase(
            event: .errorEvent(code: "rate_limit_exceeded", message: "Rate limit reached."),
            expectation: .error(.rateLimited(retryAfter: nil))
        ),
        StreamErrorCase(
            event: .errorEvent(
                code: "usage_not_included",
                message: "Your plan does not include Codex."
            ),
            expectation: .error(
                .invalidRequest(
                    message: "usage_not_included: Your plan does not include Codex."
                )
            )
        ),
        StreamErrorCase(
            event: .responseFailed(
                error: #"{"code":"usage_not_included","message":"Your plan does not include Codex."}"#
            ),
            expectation: .error(
                .invalidRequest(
                    message: "usage_not_included: Your plan does not include Codex."
                )
            )
        ),
        StreamErrorCase(
            event: LKAIServerSentEvent(
                event: "error",
                data: #"{"type":"error","error":{"type":"invalid_request_error","code":"usage_not_included","message":"Your plan does not include Codex."}}"#
            ),
            expectation: .error(
                .invalidRequest(
                    message: "usage_not_included: Your plan does not include Codex."
                )
            )
        ),
        StreamErrorCase(
            event: LKAIServerSentEvent(
                event: "error",
                data: #"{"type":"error","error":{"type":"insufficient_quota","code":"credit_balance_exhausted","message":"You have no credits remaining."}}"#
            ),
            expectation: .error(.quotaExceeded)
        ),
        StreamErrorCase(
            event: .responseFailed(
                error: #"{"code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}"#
            ),
            expectation: .error(
                .invalidRequest(message: "Your input exceeds the context window of this model.")
            )
        ),
        StreamErrorCase(
            event: .errorEvent(
                code: "usage_limit_reached",
                message: "The usage limit has been reached"
            ),
            expectation: .invalidResponse(
                containing: ["usage_limit_reached", "The usage limit has been reached"]
            )
        ),
        StreamErrorCase(
            event: .responseFailed(
                error: #"{"code":"server_error","message":"The model failed to generate a response."}"#
            ),
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        StreamErrorCase(
            event: .responseFailed(error: #"{"code":"usage_not_included"}"#),
            expectation: .error(.invalidRequest(message: "usage_not_included"))
        ),
        StreamErrorCase(
            event: LKAIServerSentEvent(
                event: "error",
                data: #"{"type":"error","error":{"type":"usage_not_included","message":"Your plan does not include Codex."}}"#
            ),
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
    ] as [StreamErrorCase]

    // spectra-scenario: codex-provider / Classify HTTP error responses
    // spectra-scenario: codex-provider / Classify HTTP error responses / error responses
    /// 驗證非 2xx 的 Codex 回應，依序判斷方案用量、OpenAI 格式的規則與只有 `detail` 的格式後，
    /// 分類為範例表預期的錯誤
    ///
    /// - Parameter testCase: 一列範例：狀態碼、額外的標頭、回應內容與預期的錯誤
    /// - Note: `usage_limit_reached` 與 `usage_not_included` 優先於狀態碼與 `retry-after`，
    ///   所以帶 `retry-after` 的 429 也不是限流：前者是額度用完，後者是帶代碼與說明的無效請求
    /// - Note: `detail` 是帶 `code` 的物件時，402、403 與其他無效請求的狀態碼都是帶代碼的無效請求；
    ///   沒有可用的 `code`，或狀態碼是 401、429、5xx 時走預設分類
    /// - Note: 402、403 沒有 `detail` 的代碼時改用 `error.code`；政策性阻擋與額度用完優先於它
    /// - Note: 同時帶 `detail` 與 `error` 的 400，以 `error.message` 分類，兩者文字相同
    /// - Note: `detail` 是驗證錯誤的清單時，每一項寫成「位置: 說明」，各項以分號串接；`input` 不放進錯誤
    /// - Note: 清單的某一項沒有 `msg` 時，整個 `detail` 不採用，走預設分類，所以 422 沒有訊息
    /// - Note: 401 即使帶 `usage_not_included` 也是金鑰無效，不保留服務的文字
    /// - Note: 401 的 `detail` 與 403 的字串 `detail` 不保留，走預設分類；429 限流與 5xx 讀 `retry-after`
    /// - Note: 內容不是 JSON 的回應，也走預設分類
    @Test(.timeLimit(.minutes(1)), arguments: LKOpenAICodexClientErrorTests.errorResponseCases)
    func invoke_Codex的HTTP錯誤回應_依內容格式與狀態碼分類為範例表的錯誤(
        testCase: ErrorResponseCase
    ) async throws {
        // Given
        let headers = ["content-type": "application/json"]
            .merging(testCase.extraHeaders) { _, new in new }
        let mock = LKAIMockHTTPClient(statusCode: testCase.statusCode, headers: headers)
        mock.yield(testCase.body)
        mock.finish()
        let client = LKOpenAICodexClient(accessToken: "codex-test-token", httpClient: mock)

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKOpenAICodexClientTestSupport.validRequest,
            mode: .invoke
        )

        // Then
        let error = try #require(actualError)
        #expect(error == testCase.expectedError)
    }

    // spectra-scenario: chat-client / Every provider client redacts its own credential
    // spectra-scenario: chat-client / Every provider client redacts its own credential / provider clients
    /// 驗證 Codex 在錯誤說明中回顯 access token 時，丟出的錯誤把 token 換成 `[REDACTED]`
    @Test(.timeLimit(.minutes(1)))
    func invoke_錯誤說明回顯token_丟出的錯誤遮蔽token() async throws {
        // Given
        let mock = LKAIMockHTTPClient(
            statusCode: 400,
            headers: ["content-type": "application/json"]
        )
        mock.yield(#"{"detail":"Token test-secret-123 is malformed."}"#)
        mock.finish()
        let client = LKOpenAICodexClient(accessToken: "test-secret-123", httpClient: mock)

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKOpenAICodexClientTestSupport.validRequest,
            mode: .invoke
        )

        // Then
        let error = try #require(actualError)
        #expect(error == .invalidRequest(message: "Token [REDACTED] is malformed."))
    }

    // spectra-scenario: codex-provider / Redact an access token echoed in a plan or workspace error
    // spectra-scenario: codex-provider / Redact an access token echoed in a plan or workspace error / echoed access tokens
    /// 驗證方案不含 Codex 的說明與 `detail` 的代碼回顯 access token 時，錯誤把 token 換成 `[REDACTED]`，而且不可重試
    ///
    /// - Parameter testCase: 一列範例：狀態碼、回應內容與預期的訊息
    @Test(.timeLimit(.minutes(1)), arguments: LKOpenAICodexClientErrorTests.echoedTokenCases)
    func invoke_方案或工作區錯誤回顯token_丟出不可重試的錯誤並遮蔽token(
        testCase: EchoedTokenCase
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient(
            statusCode: testCase.statusCode,
            headers: ["content-type": "application/json"]
        )
        mock.yield(testCase.body)
        mock.finish()
        let client = LKOpenAICodexClient(accessToken: "test-secret-123", httpClient: mock)

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKOpenAICodexClientTestSupport.validRequest,
            mode: .invoke
        )

        // Then
        let error = try #require(actualError)
        #expect(error == .invalidRequest(message: testCase.expectedMessage))
        #expect(!error.isRetryable)
    }

    // spectra-scenario: codex-provider / Report an effort level the API rejects
    /// 驗證 Codex 以 400 拒絕 `minimal` 時，串流與非串流呼叫送出的 `reasoning` 都是 `{"effort":"minimal"}`，
    /// 並丟出訊息為服務原文的 `.invalidRequest`
    ///
    /// - Parameter mode: 呼叫方式，串流或非串流
    /// - Note: 回應內容與預期的訊息都是規格中的字面值，`minimal` 是 client 照原樣送出的等級，不在送出前擋下
    /// - Note: 回應是 OpenAI 格式的 400，`httpError` 交給 OpenAI 的規則，成為帶 `error.message` 的無效請求
    @Test(.timeLimit(.minutes(1)), arguments: LKAIChatClientProtocolTestSupport.CallMode.allCases)
    func stream與invoke_Codex拒絕effort等級_送出minimal並丟出帶服務原文的invalidRequest(
        mode: LKAIChatClientProtocolTestSupport.CallMode
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient(
            statusCode: 400,
            headers: ["content-type": "application/json"]
        )
        mock.yield(#"{"error":{"code":"unsupported_value","message":"Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model. Supported values are: 'none', 'low', 'medium', 'high', 'xhigh', and 'max'.","param":"reasoning.effort","type":"invalid_request_error"}}"#)
        mock.finish()
        let client = LKOpenAICodexClient(accessToken: "codex-test-token", httpClient: mock)
        let request = LKAIChatRequest(
            model: "gpt-6-luna",
            messages: [LKAIMessage(role: .user, text: "Hi")],
            maxOutputTokens: 1024,
            effort: .minimal
        )
        let expectedReasoning = try LKAITestJSON.jsonFragment(from: #"{"effort":"minimal"}"#)
        let expectedError = LKAIError.invalidRequest(
            message: """
                Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model. \
                Supported values are: 'none', 'low', 'medium', 'high', 'xhigh', and 'max'.
                """
        )

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: request,
            mode: mode
        )

        // Then
        let recorded = try #require(mock.requests.first)
        let recordedBody = try LKAITestJSON.jsonObject(from: #require(recorded.httpBody))
        #expect(recordedBody["reasoning"] as? NSObject == expectedReasoning)
        let error = try #require(actualError)
        #expect(error == expectedError)
    }

    // spectra-scenario: codex-provider / Error in the middle of a stream
    // spectra-scenario: codex-provider / Error in the middle of a stream / stream errors
    /// 驗證串流中途的 `error` 事件與 `response.failed` 事件沿用 OpenAI 的規則，
    /// 只有 `usage_not_included` 回報帶代碼與說明的無效請求：先交出已收到的文字，再以範例表預期的結果結束
    ///
    /// - Parameter testCase: 一列範例：要推送的錯誤事件，以及預期的結果
    /// - Note: 錯誤事件之後再接一個 `response.completed`，忽略錯誤事件的實作會多交出一個完成事件，
    ///   測試就會失敗
    /// - Note: `usage_not_included` 不是 OpenAI 規則認得的代碼，Codex 例外回報無效請求，
    ///   `error` 事件與 `response.failed` 的 `response.error` 都一樣
    /// - Note: `usage_limit_reached` 只出現在 HTTP 429，串流不處理，所以只比對是無效回應，
    ///   而且說明文字同時含代碼與 `message`
    @Test(.timeLimit(.minutes(1)), arguments: LKOpenAICodexClientErrorTests.streamErrorCases)
    func stream_Codex串流中途的錯誤事件_先交出文字再以範例表的錯誤結束(
        testCase: StreamErrorCase
    ) async throws {
        // Given
        let client = LKOpenAICodexClientTestSupport.makeClient(events: [
            .outputTextDelta("Hel"),
            testCase.event,
            .responseCompleted(),
        ])

        // When
        let outcome = await LKAIChatClientProtocolTestSupport.collectOutcome(
            from: client,
            request: LKOpenAICodexClientTestSupport.validRequest
        )

        // Then
        #expect(outcome.events == [.textDelta("Hel")])
        let error = try #require(outcome.error)
        #expect(testCase.expectation.matches(error), "Actual error: \(error)")
    }
}

// MARK: - Nested Types

extension LKOpenAICodexClientErrorTests {

    /// HTTP 錯誤回應範例表的一列：狀態碼、額外的標頭、回應內容，以及預期的錯誤
    struct ErrorResponseCase: Sendable {

        /// HTTP 狀態碼
        let statusCode: Int

        /// 除了 `content-type`（一律為 application/json）以外的標頭，例如 `retry-after`
        let extraHeaders: [String: String]

        /// 回應內容，推送成一行
        let body: String

        /// 預期丟出的錯誤
        let expectedError: LKAIError
    }

    /// 回顯 access token 範例表的一列：狀態碼、回應內容，以及遮蔽後預期的訊息
    struct EchoedTokenCase: Sendable {

        /// HTTP 狀態碼
        let statusCode: Int

        /// 回應內容，含有 client 的 access token
        let body: String

        /// 預期的無效請求訊息，token 已換成 `[REDACTED]`
        let expectedMessage: String
    }

    /// 串流中途錯誤事件範例表的一列：要推送的事件，以及預期的結果
    struct StreamErrorCase: Sendable {

        /// 要推送的 `error` 或 `response.failed` 事件
        let event: LKAIServerSentEvent

        /// 預期的結果
        let expectation: LKAIErrorTestSupport.Expectation
    }
}
