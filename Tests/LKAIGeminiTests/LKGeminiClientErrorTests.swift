//
//  LKGeminiClientErrorTests.swift
//  LKAIGeminiTests
//
//  Created by Leo Ho on 2026/11/22.
//

import Foundation
import LKAICore
import LKAITestSupport
import Testing

@testable import LKAIGemini

/// `LKGeminiClient` 的錯誤對應測試，以 `LKAIMockHTTPClient` 回出各種錯誤回應與 `error` 事件，不連網
struct LKGeminiClientErrorTests {

    // MARK: - Properties

    /// HTTP 錯誤回應的範例表，每一列是一種錯誤回應與它預期的錯誤
    private static let errorResponseCases = [
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"error":{"message":"Input blocked: prohibited content.","code":"prohibited_content"}}"#,
            expectedError: .refused(detail: "prohibited_content")
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"error":{"message":"The response was blocked.","code":"safety"}}"#,
            expectedError: .refused(detail: "safety")
        ),
        ErrorResponseCase(
            statusCode: 402,
            extraHeaders: [:],
            body: #"{"error":{"message":"Your Prepay credit balance is depleted.","code":"payment_required"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: ["retry-after": "20"],
            body: #"{"error":{"message":"You have exceeded your daily quota.","code":"quota_exceeded"}}"#,
            expectedError: .quotaExceeded
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: ["retry-after": "27"],
            body: #"{"error":{"message":"Rate limit exceeded. Please retry in 27s.","code":"too_many_requests"}}"#,
            expectedError: .rateLimited(retryAfter: .seconds(27))
        ),
        ErrorResponseCase(
            statusCode: 429,
            extraHeaders: [:],
            body: #"{"error":{"message":"Rate limit exceeded.","code":"rate_limit_exceeded"}}"#,
            expectedError: .rateLimited(retryAfter: nil)
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"error":{"message":"max_output_tokens greater than 1048576 is not supported.","code":"invalid_request"}}"#,
            expectedError: .invalidRequest(
                message: "max_output_tokens greater than 1048576 is not supported."
            )
        ),
        ErrorResponseCase(
            statusCode: 404,
            extraHeaders: [:],
            body: #"{"error":{"message":"Model 'gemini-0' not found.","code":"not_found"}}"#,
            expectedError: .invalidRequest(message: "Model 'gemini-0' not found.")
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"error":{"code":"invalid_request"}}"#,
            expectedError: .invalidRequest(message: nil)
        ),
        ErrorResponseCase(
            statusCode: 503,
            extraHeaders: ["retry-after": "5"],
            body: #"{"error":{"message":"This model is currently experiencing high demand.","code":"service_unavailable"}}"#,
            expectedError: .serviceUnavailable(statusCode: 503, retryAfter: .seconds(5))
        ),
        ErrorResponseCase(
            statusCode: 500,
            extraHeaders: [:],
            body: #"{"error":{"message":"An internal error has occurred.","code":"api_error"}}"#,
            expectedError: .serviceUnavailable(statusCode: 500, retryAfter: nil)
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"API_KEY_INVALID","domain":"googleapis.com"}]}}]"#,
            expectedError: .invalidAPIKey
        ),
        ErrorResponseCase(
            statusCode: 401,
            extraHeaders: [:],
            body: #"[{"error":{"code":401,"message":"API key not valid. Please pass a valid API key.","status":"UNAUTHENTICATED","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"ACCESS_TOKEN_TYPE_UNSUPPORTED"}]}}]"#,
            expectedError: .invalidAPIKey
        ),
        ErrorResponseCase(
            statusCode: 403,
            extraHeaders: [:],
            body: #"[{"error":{"code":403,"message":"Permission denied on the service.","status":"PERMISSION_DENIED","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"ACCESS_DENIED"}]}}]"#,
            expectedError: .permissionDenied
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"API_KEY_INVALID"}]}}"#,
            expectedError: .invalidAPIKey
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"[{"error":{"code":400,"message":"Request contains an invalid argument.","status":"INVALID_ARGUMENT"}}]"#,
            expectedError: .invalidRequest(message: "Request contains an invalid argument.")
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT"}}]"#,
            expectedError: .invalidRequest(
                message: "API key not valid. Please pass a valid API key."
            )
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"{"error":{"code":400,"message":"User location is not supported for the API use.","status":"FAILED_PRECONDITION"}}"#,
            expectedError: .invalidRequest(
                message: "User location is not supported for the API use."
            )
        ),
        ErrorResponseCase(
            statusCode: 400,
            extraHeaders: [:],
            body: #"[{"error":{"code":400,"status":"INVALID_ARGUMENT"}}]"#,
            expectedError: .invalidRequest(message: nil)
        ),
        ErrorResponseCase(
            statusCode: 502,
            extraHeaders: [:],
            body: "<html>Bad Gateway</html>",
            expectedError: .serviceUnavailable(statusCode: 502, retryAfter: nil)
        ),
    ] as [ErrorResponseCase]

    /// 服務拒絕思考等級的範例表，每一列是一個被拒絕的思考等級、服務的錯誤回應與預期的訊息
    private static let rejectedEffortCases = [
        RejectedEffortCase(
            effort: .noReasoning,
            expectedGenerationConfig: #"{"max_output_tokens":1024,"thinking_level":"none"}"#,
            responseBody: #"{"error":{"message":"The value 'none' is not supported for 'generation_config.thinking_level'. Supported values: 'minimal', 'low', 'medium', 'high', 'xhigh'.","code":"invalid_request"}}"#,
            expectedMessage: """
                The value 'none' is not supported for 'generation_config.thinking_level'. \
                Supported values: 'minimal', 'low', 'medium', 'high', 'xhigh'.
                """
        ),
        RejectedEffortCase(
            effort: .xhigh,
            expectedGenerationConfig: #"{"max_output_tokens":1024,"thinking_level":"xhigh"}"#,
            responseBody: #"{"error":{"message":"Thinking level THINKING_LEVEL_XHIGH is not supported for this model. Please retry with other thinking level.","code":"invalid_request"}}"#,
            expectedMessage: """
                Thinking level THINKING_LEVEL_XHIGH is not supported for this model. \
                Please retry with other thinking level.
                """
        ),
    ] as [RejectedEffortCase]

    /// 串流中途 `error` 事件的範例表，每一列是 `error` 事件的 data 與它預期的結果
    private static let errorEventCases = [
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"safety","message":"Blocked."}}"#,
            expectation: .error(.refused(detail: "safety"))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"recitation","message":"Blocked."}}"#,
            expectation: .error(.refused(detail: "recitation"))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"rate_limit_exceeded","message":"Rate limit exceeded."}}"#,
            expectation: .error(.rateLimited(retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"too_many_requests","message":"Too many requests."}}"#,
            expectation: .error(.rateLimited(retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"quota_exceeded","message":"Daily quota exceeded."}}"#,
            expectation: .error(.quotaExceeded)
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"api_error","message":"Internal error."}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"bad_gateway","message":"Bad gateway."}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 502, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"service_unavailable","message":"High demand."}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 503, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"gateway_timeout","message":"Deadline expired before operation could complete."}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 504, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"deadline_exceeded","message":"Deadline exceeded."}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 504, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"authentication","message":"API key not valid."}}"#,
            expectation: .error(.invalidAPIKey)
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"permission_denied","message":"Permission denied."}}"#,
            expectation: .error(.permissionDenied)
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"invalid_request","message":"Invalid request."}}"#,
            expectation: .error(.invalidRequest(message: "Invalid request."))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":"new_unknown_code","message":"Something went wrong."}}"#,
            expectation: .invalidResponse(containing: ["new_unknown_code", "Something went wrong."])
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":null,"message":"Something went wrong."}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{}}"#,
            expectation: .error(.serviceUnavailable(statusCode: 500, retryAfter: nil))
        ),
        ErrorEventCase(
            data: #"{"event_type":"error"}"#,
            expectation: .invalidResponse(containing: [])
        ),
        ErrorEventCase(
            data: #"{"event_type":"error","error":{"code":500,"message":"Something went wrong."}}"#,
            expectation: .invalidResponse(containing: [])
        ),
    ] as [ErrorEventCase]

    // spectra-scenario: gemini-provider / Classify HTTP error responses
    // spectra-scenario: gemini-provider / Classify HTTP error responses / error responses
    /// 驗證非 2xx 的 Interactions API 回應依兩種錯誤格式與狀態碼分類，結果與範例表預期的錯誤一致
    ///
    /// - Parameter testCase: 一列範例：狀態碼、額外的標頭、回應內容與預期的錯誤
    /// - Note: 被擋下的代碼與額度的代碼優先於狀態碼，所以 400 與 429 也可能分類成拒答或額度用完
    /// - Note: 額度用完的回應即使帶 `retry-after` 標頭，也不是限流，不帶等待時間
    /// - Note: Google 通用格式只有 `details` 裡有 `API_KEY_INVALID` 的才是無效的金鑰；其餘的 400 是無效請求，帶服務的訊息
    /// - Note: 401、402、403 與 429 限流、5xx 以及內容不是 JSON 的回應，走 chat-client 的預設狀態碼分類
    @Test(.timeLimit(.minutes(1)), arguments: LKGeminiClientErrorTests.errorResponseCases)
    func invoke_HTTP錯誤回應_依錯誤內容與狀態碼分類為範例表的錯誤(testCase: ErrorResponseCase) async throws {
        // Given
        let headers = ["content-type": "application/json"]
            .merging(testCase.extraHeaders) { _, new in new }
        let mock = LKAIMockHTTPClient(statusCode: testCase.statusCode, headers: headers)
        mock.yield(testCase.body)
        mock.finish()
        let client = LKGeminiClient(apiKey: "test-key", httpClient: mock)

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKGeminiClientTestSupport.validRequest,
            mode: .invoke
        )

        // Then
        let error = try #require(actualError)
        #expect(error == testCase.expectedError)
    }

    // spectra-scenario: chat-client / Every provider client redacts its own credential
    // spectra-scenario: chat-client / Every provider client redacts its own credential / provider clients
    /// 驗證 Google 通用格式的錯誤訊息回顯 API 金鑰時，丟出的錯誤把金鑰換成 `[REDACTED]`
    @Test(.timeLimit(.minutes(1)))
    func invoke_錯誤訊息回顯金鑰_丟出的錯誤遮蔽金鑰() async throws {
        // Given
        let mock = LKAIMockHTTPClient(
            statusCode: 400,
            headers: ["content-type": "application/json"]
        )
        mock.yield(#"{"error":{"code":400,"message":"Key test-secret-123 is malformed.","status":"INVALID_ARGUMENT"}}"#)
        mock.finish()
        let client = LKGeminiClient(apiKey: "test-secret-123", httpClient: mock)

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKGeminiClientTestSupport.validRequest,
            mode: .invoke
        )

        // Then
        let error = try #require(actualError)
        #expect(error == .invalidRequest(message: "Key [REDACTED] is malformed."))
    }

    // spectra-scenario: gemini-provider / Report an effort level the API rejects
    // spectra-scenario: gemini-provider / Report an effort level the API rejects / rejected effort levels
    /// 驗證服務拒絕思考等級時，串流與非串流呼叫都照原樣送出該等級，並丟出 `invalidRequest`，訊息是服務回傳的原文
    ///
    /// - Parameters:
    ///   - testCase: 一列範例：送出的思考等級、預期送出的 `generation_config`、服務回傳的 400 內容與預期的訊息
    ///   - mode: 呼叫方式，串流或非串流
    @Test(
        .timeLimit(.minutes(1)),
        arguments: LKGeminiClientErrorTests.rejectedEffortCases,
        LKAIChatClientProtocolTestSupport.CallMode.allCases
    )
    func stream與invoke_服務拒絕的思考等級_照原樣送出並丟出帶服務原文的invalidRequest(
        testCase: RejectedEffortCase,
        mode: LKAIChatClientProtocolTestSupport.CallMode
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient(
            statusCode: 400,
            headers: ["content-type": "application/json"]
        )
        mock.yield(testCase.responseBody)
        mock.finish()
        let client = LKGeminiClient(apiKey: "test-key", httpClient: mock)
        let request = LKAIChatRequest(
            model: "gemini-3.5-flash-lite",
            messages: [LKAIMessage(role: .user, text: "Hi")],
            maxOutputTokens: 1024,
            effort: testCase.effort
        )
        let expectedGenerationConfig = try LKAITestJSON.jsonFragment(
            from: testCase.expectedGenerationConfig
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
        #expect(recordedBody["generation_config"] as? NSObject == expectedGenerationConfig)
        let error = try #require(actualError)
        #expect(error == .invalidRequest(message: testCase.expectedMessage))
    }

    // spectra-scenario: gemini-provider / Error event in the middle of a stream
    // spectra-scenario: gemini-provider / Error event in the middle of a stream / error event data
    /// 驗證串流中途的 `error` 事件依 `error.code` 分類：先交出已收到的文字，再以範例表預期的結果結束
    ///
    /// - Parameter testCase: 一列範例：`error` 事件的 data，以及預期的結果
    /// - Note: `error` 事件之後再接一個狀態是 `completed` 的 `interaction.completed`，
    ///   忽略 `error` 事件的實作會多交出一個完成事件，測試就會失敗
    /// - Note: 不認得的代碼只比對是無效回應，而且說明文字同時含代碼與 `message`
    /// - Note: 沒有 `error` 物件，以及 `code` 是數字的列，只比對是無效回應，原因文字不比對
    @Test(.timeLimit(.minutes(1)), arguments: LKGeminiClientErrorTests.errorEventCases)
    func stream_串流中途的error事件_先交出文字再以範例表的錯誤結束(testCase: ErrorEventCase) async throws {
        // Given
        let client = LKGeminiClientTestSupport.makeClient(events: [
            .stepStart(index: 0, type: "model_output"),
            .stepDelta(index: 0, text: "Hel"),
            LKAIServerSentEvent(event: "error", data: testCase.data),
            .interactionCompleted(),
        ])

        // When
        let outcome = await LKAIChatClientProtocolTestSupport.collectOutcome(
            from: client,
            request: LKGeminiClientTestSupport.validRequest
        )

        // Then
        #expect(outcome.events == [.textDelta("Hel")])
        let error = try #require(outcome.error)
        #expect(testCase.expectation.matches(error), "Actual error: \(error)")
    }
}

// MARK: - Nested Types

extension LKGeminiClientErrorTests {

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

    /// 串流中途 `error` 事件範例表的一列：事件的 data，以及預期的結果
    struct ErrorEventCase: Sendable {

        /// `error` 事件的 data，一段 JSON 文字
        let data: String

        /// 預期的結果
        let expectation: LKAIErrorTestSupport.Expectation
    }

    /// 服務拒絕思考等級範例表的一列：送出的思考等級、預期送出的 `generation_config`、服務回傳的 HTTP 400 內容，以及預期的訊息
    struct RejectedEffortCase: Sendable {

        /// 送出的思考等級
        let effort: LKAIEffort

        /// 預期送出的 `generation_config`，一段 JSON 文字，`thinking_level` 是照原樣送出的等級
        let expectedGenerationConfig: String

        /// 服務回傳的 HTTP 400 回應內容，一段 JSON 文字
        let responseBody: String

        /// 預期丟出的 `invalidRequest` 訊息，是服務回傳的原文
        let expectedMessage: String
    }
}
