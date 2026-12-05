//
//  LKOpenAICodexClientErrorTests.swift
//  LKAIOpenAITests
//
//  Created by Leo Ho on 2026/12/5.
//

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
            expectedError: .quotaExceeded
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
    ] as [ErrorResponseCase]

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
            expectation: .invalidResponse(
                containing: ["usage_not_included", "Your plan does not include Codex."]
            )
        ),
        StreamErrorCase(
            event: .responseFailed(
                error: #"{"code":"server_error","message":"The model failed to generate a response."}"#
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
    ///   所以帶 `retry-after` 的 429 也是額度用完，不是限流
    /// - Note: 同時帶 `detail` 與 `error` 的 400，以 `error.message` 分類，兩者文字相同
    /// - Note: 401 與 403 的 `detail` 不保留，走預設分類；429 限流與 5xx 讀 `retry-after`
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

    // spectra-scenario: codex-provider / Error in the middle of a stream
    // spectra-scenario: codex-provider / Error in the middle of a stream / stream errors
    /// 驗證串流中途的 `error` 事件與 `response.failed` 事件沿用 OpenAI 的規則：
    /// 先交出已收到的文字，再以範例表預期的結果結束
    ///
    /// - Parameter testCase: 一列範例：要推送的錯誤事件，以及預期的結果
    /// - Note: 錯誤事件之後再接一個 `response.completed`，忽略錯誤事件的實作會多交出一個完成事件，
    ///   測試就會失敗
    /// - Note: `usage_not_included` 在串流中不是 OpenAI 規則認得的代碼，只比對是無效回應，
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

    /// 串流中途錯誤事件範例表的一列：要推送的事件，以及預期的結果
    struct StreamErrorCase: Sendable {

        /// 要推送的 `error` 或 `response.failed` 事件
        let event: LKAIServerSentEvent

        /// 預期的結果
        let expectation: LKAIErrorTestSupport.Expectation
    }
}
