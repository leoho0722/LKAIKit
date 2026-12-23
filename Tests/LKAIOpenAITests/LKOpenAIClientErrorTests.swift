//
//  LKOpenAIClientErrorTests.swift
//  LKAIOpenAITests
//
//  Created by Leo Ho on 2026/11/22.
//

import Foundation
import LKAICore
import LKAITestSupport
import Testing

@testable import LKAIOpenAI

/// `LKOpenAIClient` 的錯誤對應測試，以 `LKAIMockHTTPClient` 回出各種錯誤回應、`error` 事件與 `response.failed` 事件，不連網
struct LKOpenAIClientErrorTests {

    // MARK: - Properties

    /// HTTP 錯誤回應的範例表，每一列是一種錯誤回應與它預期的錯誤
    private static let errorResponseCases = [
        ErrorResponseCase(
            statusCode: 401,
            extraHeaders: [:],
            body: #"{"error":{"message":"Incorrect API key provided.","type":"invalid_request_error","code":"invalid_api_key"}}"#,
            expectedError: .invalidAPIKey
        ),
        ErrorResponseCase(
            statusCode: 402,
            extraHeaders: [:],
            body: #"{"error":{"message":"Payment required.","type":"invalid_request_error","code":null}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"error":{"message":"Country, region, or territory not supported","type":"request_forbidden","code":"unsupported_country_region_territory"}}"#,
            expectedError: .permissionDenied
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"{"error":{"message":"This request was stopped by misalignment monitoring.","type":"invalid_request_error","code":"misalignment_policy_violation"}}"#,
            expectedError: .refused(detail: "misalignment_policy_violation")
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"error":{"message":"This request was flagged as potentially suspicious.","type":"invalid_request_error","code":"cyber_policy"}}"#,
            expectedError: .refused(detail: "cyber_policy")
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: ["retry-after": "20"],
            body: #"{"error":{"message":"Rate limit reached for requests","type":"requests","code":"rate_limit_exceeded"}}"#,
            expectedError: .rateLimited(retryAfter: .seconds(20))
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"message":"Please slow down.","type":"rate_limit_error","code":"slow_down"}}"#,
            expectedError: .rateLimited(retryAfter: nil)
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
            body: #"{"error":{"message":"Your credit balance is exhausted.","type":"insufficient_quota","code":"credit_balance_exhausted"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"message":"Organization spend limit exceeded.","type":"requests","code":"organization_spend_limit_exceeded"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"message":"Project spend limit exceeded.","type":"requests","code":"project_spend_limit_exceeded"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"message":"Organization usage limit exceeded.","type":"requests","code":"organization_usage_limit_exceeded"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"message":"API key spend limit exceeded.","type":"requests","code":"api_key_spend_limit_exceeded"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"message":"Billing hard limit reached.","type":"requests","code":"billing_hard_limit_reached"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"message":"Quota exhausted.","type":"insufficient_quota","code":null}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"type":"insufficient_quota","code":"insufficient_quota"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"error":{"message":"Your input exceeds the context window of this model.","type":"invalid_request_error","code":null}}"#,
            expectedError: .invalidRequest(
                message: "Your input exceeds the context window of this model."
            )
        ),
        ErrorResponseCase(
            statusCode: 404,
            extraHeaders: [:],
            body: #"{"error":{"message":"The model 'gpt-0' does not exist.","type":"invalid_request_error","code":"model_not_found"}}"#,
            expectedError: .invalidRequest(message: "The model 'gpt-0' does not exist.")
        ),
        ErrorResponseCase(
            statusCode: 503,
            extraHeaders: ["retry-after": "5"],
            body: #"{"error":{"message":"Model temporarily overloaded","type":"service_unavailable_error","code":"server_is_overloaded"}}"#,
            expectedError: .serviceUnavailable(statusCode: 503, retryAfter: .seconds(5))
        ),
        ErrorResponseCase(
            statusCode: 500,
            extraHeaders: [:],
            body: #"{"error":{"message":"The server had an error while processing your request.","type":"server_error","code":null}}"#,
            expectedError: .serviceUnavailable(statusCode: 500, retryAfter: nil)
        ),
        ErrorResponseCase(
            statusCode: 502,
            extraHeaders: [:],
            body: "<html>Bad Gateway</html>",
            expectedError: .serviceUnavailable(statusCode: 502, retryAfter: nil)
        ),
    ] as [ErrorResponseCase]

    /// 串流中途 `error` 事件的範例表，每一列是要推送的事件，以及預期的結果
    private static let errorEventCases = [
        ErrorEventCase(
            code: "rate_limit_exceeded",
            message: "Rate limit reached.",
            expectation: .error(.rateLimited(retryAfter: nil))
        ),
        ErrorEventCase(
            code: "slow_down",
            message: "Please slow down.",
            expectation: .error(.rateLimited(retryAfter: nil))
        ),
        ErrorEventCase(
            code: "insufficient_quota",
            message: "You exceeded your current quota.",
            expectation: .error(.quotaExceeded)
        ),
        ErrorEventCase(
            code: "credit_balance_exhausted",
            message: "Your credit balance is exhausted.",
            expectation: .error(.quotaExceeded)
        ),
        ErrorEventCase(
            code: "api_key_spend_limit_exceeded",
            message: "API key spend limit exceeded.",
            expectation: .error(.quotaExceeded)
        ),
        ErrorEventCase(
            code: "server_is_overloaded",
            message: "Model temporarily overloaded",
            expectation: .error(.serviceUnavailable(statusCode: 503, retryAfter: nil))
        ),
        ErrorEventCase(
            code: "server_error",
            message: "The model failed to generate a response.",
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        ErrorEventCase(
            code: "vector_store_timeout",
            message: "Vector store timed out.",
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        ErrorEventCase(
            code: "cyber_policy",
            message: "Request flagged.",
            expectation: .error(.refused(detail: "cyber_policy"))
        ),
        ErrorEventCase(
            code: "bio_policy",
            message: "Request blocked.",
            expectation: .error(.refused(detail: "bio_policy"))
        ),
        ErrorEventCase(
            code: "misalignment_policy_violation",
            message: "Request stopped.",
            expectation: .error(.refused(detail: "misalignment_policy_violation"))
        ),
        ErrorEventCase(
            code: "invalid_prompt",
            message: "Invalid prompt.",
            expectation: .error(.invalidRequest(message: "Invalid prompt."))
        ),
        ErrorEventCase(
            code: "data_residency_mismatch",
            message: "Data residency mismatch.",
            expectation: .error(.invalidRequest(message: "Data residency mismatch."))
        ),
        ErrorEventCase(
            code: "context_length_exceeded",
            message: "Your input exceeds the context window of this model.",
            expectation: .error(
                .invalidRequest(message: "Your input exceeds the context window of this model.")
            )
        ),
        ErrorEventCase(
            code: "new_unknown_code",
            message: "Something went wrong.",
            expectation: .invalidResponse(containing: ["new_unknown_code", "Something went wrong."])
        ),
        ErrorEventCase(
            code: nil,
            message: "Something went wrong.",
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"type":"error","sequence_number":1}"#,
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"type":"error","code":500,"message":"Something went wrong.","param":null,"sequence_number":1}"#,
            expectation: .invalidResponse(containing: [])
        ),
    ] as [ErrorEventCase]

    /// 帶巢狀 `error` 物件的 `error` 事件的範例表，每一列是事件的 `data`，以及預期的結果
    private static let nestedErrorEventCases = [
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"insufficient_quota","code":"credit_balance_exhausted","message":"You have no credits remaining.","param":null}}"#,
            expectation: .error(.quotaExceeded)
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"insufficient_quota","code":null,"message":"You exceeded your current quota."}}"#,
            expectation: .error(.quotaExceeded)
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"invalid_request_error","code":"cyber_policy","message":"Request flagged."}}"#,
            expectation: .error(.refused(detail: "cyber_policy"))
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"insufficient_quota","code":"bio_policy","message":"Request blocked."}}"#,
            expectation: .error(.refused(detail: "bio_policy"))
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"server_error","code":null,"message":"Sorry, something went wrong.","param":null}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"new_type","code":"new_unknown_code","message":"Something went wrong."}}"#,
            expectation: .invalidResponse(containing: ["new_unknown_code", "Something went wrong."])
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"invalid_request_error","code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}}"#,
            expectation: .error(
                .invalidRequest(message: "Your input exceeds the context window of this model.")
            )
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"invalid_request_error","code":null,"message":"Your input exceeds the context window of this model."}}"#,
            expectation: .error(
                .invalidRequest(message: "Your input exceeds the context window of this model.")
            )
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"invalid_request_error","code":"new_unknown_code","message":"Something went wrong."}}"#,
            expectation: .invalidResponse(containing: ["new_unknown_code", "Something went wrong."])
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"type":"error","code":5,"message":5,"error":{"code":"server_is_overloaded"}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 503, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":null,"code":"insufficient_quota","message":"You exceeded your current quota."}"#,
            expectation: .error(.quotaExceeded)
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":"server_error"}"#,
            expectation: .invalidResponse(containing: [])
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":5,"code":"server_error"}}"#,
            expectation: .invalidResponse(containing: [])
        ),
        ErrorEventCase(
            data: #"{"type":"error","error":{"type":"server_error","code":500}}"#,
            expectation: .invalidResponse(containing: [])
        ),
    ] as [ErrorEventCase]

    /// `response.failed` 事件的範例表，每一列是 `response.error` 的 JSON，以及預期的結果
    private static let failedResponseCases = [
        FailedResponseCase(
            errorJSON: #"{"code":"rate_limit_exceeded","message":"Rate limit reached."}"#,
            expectation: .error(.rateLimited(retryAfter: nil))
        ),
        FailedResponseCase(
            errorJSON: #"{"code":"server_error","message":"The model failed to generate a response."}"#,
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        FailedResponseCase(
            errorJSON: #"{"code":"bio_policy","message":"Request blocked."}"#,
            expectation: .error(.refused(detail: "bio_policy"))
        ),
        FailedResponseCase(
            errorJSON: #"{"code":"invalid_prompt","message":"Invalid prompt."}"#,
            expectation: .error(.invalidRequest(message: "Invalid prompt."))
        ),
        FailedResponseCase(
            errorJSON: #"{"code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}"#,
            expectation: .error(
                .invalidRequest(message: "Your input exceeds the context window of this model.")
            )
        ),
        FailedResponseCase(
            errorJSON: #"{"type":"insufficient_quota","code":null,"message":"You exceeded your current quota."}"#,
            expectation: .error(.quotaExceeded)
        ),
        FailedResponseCase(
            errorJSON: #"{"type":"invalid_request_error","message":"Invalid request."}"#,
            expectation: .error(.invalidRequest(message: "Invalid request."))
        ),
        FailedResponseCase(
            errorJSON: #"{"code":"new_unknown_code","message":"Something went wrong."}"#,
            expectation: .invalidResponse(containing: ["new_unknown_code", "Something went wrong."])
        ),
        FailedResponseCase(
            errorJSON: nil,
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
    ] as [FailedResponseCase]

    // spectra-scenario: openai-provider / Classify HTTP error responses
    // spectra-scenario: openai-provider / Classify HTTP error responses / error responses
    /// 驗證非 2xx 的 Responses API 回應依 `error.code`、`error.type` 與狀態碼分類，結果與範例表預期的錯誤一致
    ///
    /// - Parameter testCase: 一列範例：狀態碼、額外的標頭、回應內容與預期的錯誤
    /// - Note: 政策性阻擋與額度的代碼優先於狀態碼，所以 403 與 429 也可能分類成拒答或額度用完
    /// - Note: 額度用完的回應即使帶 `retry-after` 標頭，也不是限流，不帶等待時間
    /// - Note: 401、402、403 與 429 限流、5xx 以及內容不是 JSON 的回應，走 chat-client 的預設狀態碼分類
    @Test(.timeLimit(.minutes(1)), arguments: LKOpenAIClientErrorTests.errorResponseCases)
    func invoke_HTTP錯誤回應_依錯誤內容與狀態碼分類為範例表的錯誤(testCase: ErrorResponseCase) async throws {
        // Given
        let headers = ["content-type": "application/json"]
            .merging(testCase.extraHeaders) { _, new in new }
        let mock = LKAIMockHTTPClient(statusCode: testCase.statusCode, headers: headers)
        mock.yield(testCase.body)
        mock.finish()
        let client = LKOpenAIClient(apiKey: "test-key", httpClient: mock)

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKOpenAIClientTestSupport.validRequest,
            mode: .invoke
        )

        // Then
        let error = try #require(actualError)
        #expect(error == testCase.expectedError)
    }

    // spectra-scenario: openai-provider / Report an effort level the API rejects
    /// 驗證 API 以 400 拒絕 `minimal` 時，串流與非串流呼叫送出的 `reasoning` 都是 `{"effort":"minimal"}`，
    /// 並丟出訊息為服務原文的 `.invalidRequest`
    ///
    /// - Parameter mode: 呼叫方式，串流或非串流
    /// - Note: 回應內容與預期的訊息都是規格中的字面值，`minimal` 是 client 照原樣送出的等級，不在送出前擋下
    @Test(.timeLimit(.minutes(1)), arguments: LKAIChatClientProtocolTestSupport.CallMode.allCases)
    func stream與invoke_API拒絕effort等級_送出minimal並丟出帶服務原文的invalidRequest(
        mode: LKAIChatClientProtocolTestSupport.CallMode
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient(
            statusCode: 400,
            headers: ["content-type": "application/json"]
        )
        mock.yield(#"{"error":{"code":"unsupported_value","message":"Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model. Supported values are: 'none', 'low', 'medium', 'high', 'xhigh', and 'max'.","param":"reasoning.effort","type":"invalid_request_error"}}"#)
        mock.finish()
        let client = LKOpenAIClient(apiKey: "test-key", httpClient: mock)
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

    // spectra-scenario: openai-provider / Error event in the middle of a stream
    // spectra-scenario: openai-provider / Error event in the middle of a stream / error event codes
    /// 驗證串流中途的 `error` 事件依 `code` 分類：先交出已收到的文字，再以範例表預期的結果結束
    ///
    /// - Parameter testCase: 一列範例：`error` 事件（以 `code` 與 `message` 或原始 `data` 組出），以及預期的結果
    /// - Note: `error` 事件之後再接一個 `response.completed`，忽略 `error` 事件的實作會多交出一個完成事件，測試就會失敗
    /// - Note: 不認得的代碼只比對是無效回應，而且說明文字同時含代碼與 `message`
    /// - Note: 以 `data` 組出的兩列：沒有 `code` 與 `message` 仍解得出來，視同 null 代碼；
    ///   `code` 是數字解不出來，只比對是無效回應
    @Test(.timeLimit(.minutes(1)), arguments: LKOpenAIClientErrorTests.errorEventCases)
    func stream_串流中途的error事件_先交出文字再以範例表的錯誤結束(testCase: ErrorEventCase) async throws {
        // Given
        let client = LKOpenAIClientTestSupport.makeClient(events: [
            .outputTextDelta("Hel"),
            testCase.event,
            .responseCompleted(),
        ])

        // When
        let outcome = await LKAIChatClientProtocolTestSupport.collectOutcome(
            from: client,
            request: LKOpenAIClientTestSupport.validRequest
        )

        // Then
        #expect(outcome.events == [.textDelta("Hel")])
        let error = try #require(outcome.error)
        #expect(testCase.expectation.matches(error), "Actual error: \(error)")
    }

    // spectra-scenario: openai-provider / Error event with a nested error object
    // spectra-scenario: openai-provider / Error event with a nested error object / nested error events
    /// 驗證串流中途的 `error` 事件帶巢狀的 `error` 物件時，依裡面的 `code` 與 `type` 分類：
    /// 先交出已收到的文字，再以範例表預期的結果結束
    ///
    /// - Parameter testCase: 一列範例：`error` 事件的 `data`，以及預期的結果
    /// - Note: 有 `error` 物件時不讀最外層的 `code` 與 `message`，所以它們的型別不對也不影響分類
    /// - Note: `error` 是 null 時和沒有這個鍵相同，改讀最外層
    @Test(.timeLimit(.minutes(1)), arguments: LKOpenAIClientErrorTests.nestedErrorEventCases)
    func stream_error事件帶巢狀的error物件_依物件的內容分類為範例表的錯誤(
        testCase: ErrorEventCase
    ) async throws {
        // Given
        let client = LKOpenAIClientTestSupport.makeClient(events: [
            .outputTextDelta("Hel"),
            testCase.event,
            .responseCompleted(),
        ])

        // When
        let outcome = await LKAIChatClientProtocolTestSupport.collectOutcome(
            from: client,
            request: LKOpenAIClientTestSupport.validRequest
        )

        // Then
        #expect(outcome.events == [.textDelta("Hel")])
        let error = try #require(outcome.error)
        #expect(testCase.expectation.matches(error), "Actual error: \(error)")
    }

    // spectra-scenario: chat-client / Every provider client redacts its own credential
    // spectra-scenario: chat-client / Every provider client redacts its own credential / provider clients
    /// 驗證 `error` 事件的訊息回顯 API 金鑰時，丟出的錯誤把金鑰換成 `[REDACTED]`
    ///
    /// - Note: 錯誤來自串流中途，和 HTTP 錯誤回應走不同的路徑
    @Test(.timeLimit(.minutes(1)))
    func invoke_error事件的訊息回顯金鑰_丟出的錯誤遮蔽金鑰() async throws {
        // Given
        let mock = LKAIMockHTTPClient(
            statusCode: 200,
            headers: ["content-type": "text/event-stream"]
        )
        mock.yield(#"data: {"type":"error","error":{"type":"new_type","code":"new_code","message":"Key test-secret-123 was rejected."}}"#)
        mock.yield("")
        mock.finish()
        let client = LKOpenAIClient(apiKey: "test-secret-123", httpClient: mock)

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKOpenAIClientTestSupport.validRequest,
            mode: .invoke
        )

        // Then
        let error = try #require(actualError)
        guard case .invalidResponse(let reason) = error else {
            Issue.record("Actual error: \(error)")
            return
        }
        #expect(reason.contains("Key [REDACTED] was rejected."))
        #expect(!reason.contains("test-secret-123"))
    }

    // spectra-scenario: openai-provider / Failed response in the middle of a stream
    // spectra-scenario: openai-provider / Failed response in the middle of a stream / failed response errors
    /// 驗證串流中途的 `response.failed` 事件依 `response.error` 的 `code` 分類：先交出已收到的文字，再以範例表預期的結果結束
    ///
    /// - Parameter testCase: 一列範例：`response.error` 的 JSON（nil 表示沒有這個鍵），以及預期的結果
    /// - Note: `response.failed` 之後再接一個 `response.completed`
    /// - Note: 忽略 `response.failed` 的實作會多交出一個完成事件，測試就會失敗
    /// - Note: 不認得的代碼只比對是無效回應，而且說明文字同時含代碼與 `message`
    @Test(.timeLimit(.minutes(1)), arguments: LKOpenAIClientErrorTests.failedResponseCases)
    func stream_串流中途的responseFailed_先交出文字再以範例表的錯誤結束(
        testCase: FailedResponseCase
    ) async throws {
        // Given
        let client = LKOpenAIClientTestSupport.makeClient(events: [
            .outputTextDelta("Hel"),
            .responseFailed(error: testCase.errorJSON),
            .responseCompleted(),
        ])

        // When
        let outcome = await LKAIChatClientProtocolTestSupport.collectOutcome(
            from: client,
            request: LKOpenAIClientTestSupport.validRequest
        )

        // Then
        #expect(outcome.events == [.textDelta("Hel")])
        let error = try #require(outcome.error)
        #expect(testCase.expectation.matches(error), "Actual error: \(error)")
    }
}

// MARK: - Nested Types

extension LKOpenAIClientErrorTests {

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

    /// 串流中途 `error` 事件範例表的一列：要推送的事件，以及預期的結果
    struct ErrorEventCase: Sendable {

        /// 要推送的 `error` 事件
        let event: LKAIServerSentEvent

        /// 預期的結果
        let expectation: LKAIErrorTestSupport.Expectation

        /// 以 `code` 與 `message` 組出平的 JSON 事件
        ///
        /// - Parameters:
        ///   - code: `error` 事件的 `code`；nil 表示 JSON 裡寫成 null
        ///   - message: `error` 事件的 `message`
        ///   - expectation: 預期的結果
        init(code: String?, message: String, expectation: LKAIErrorTestSupport.Expectation) {
            self.event = .errorEvent(code: code, message: message)
            self.expectation = expectation
        }

        /// 以原始的 `data` 字串組出事件，用來表達 `code` 與 `message` 缺少或型別不對的資料
        ///
        /// - Parameters:
        ///   - data: `error` 事件的 `data`，原樣推送
        ///   - expectation: 預期的結果
        init(data: String, expectation: LKAIErrorTestSupport.Expectation) {
            self.event = LKAIServerSentEvent(event: "error", data: data)
            self.expectation = expectation
        }
    }

    /// `response.failed` 事件範例表的一列：`response.error` 的 JSON，以及預期的結果
    struct FailedResponseCase: Sendable {

        /// `response.error` 的 JSON 文字；nil 表示 `response` 裡沒有 `error` 這個鍵
        let errorJSON: String?

        /// 預期的結果
        let expectation: LKAIErrorTestSupport.Expectation
    }
}
