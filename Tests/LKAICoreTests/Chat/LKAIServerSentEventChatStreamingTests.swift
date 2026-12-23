//
//  LKAIServerSentEventChatStreamingTests.swift
//  LKAICoreTests
//
//  Created by Leo Ho on 2026/11/22.
//

import Foundation
import Synchronization
import Testing

@testable import LKAICore

/// `LKAIServerSentEventChatStreaming` 的單元測試，以假的 HTTP client、mapper 與供應商驗證共同流程
struct LKAIServerSentEventChatStreamingTests {

    // MARK: - Properties

    /// 遮蔽憑證的範例表，每一列是 client 的憑證、供應商回報的錯誤，以及 App 收到的錯誤
    private static let redactionCases = [
        RedactionCase(
            credential: "test-secret-123",
            providerError: .invalidRequest(
                message: "Header test-secret-123 is malformed: test-secret-123"
            ),
            reportedError: .invalidRequest(
                message: "Header [REDACTED] is malformed: [REDACTED]"
            )
        ),
        RedactionCase(
            credential: "test-secret-123",
            providerError: .refused(detail: "test-secret-123"),
            reportedError: .refused(detail: "[REDACTED]")
        ),
        RedactionCase(
            credential: "test-secret-123",
            providerError: .invalidResponse(
                reason: "Unrecognized stream error code new_code: test-secret-123"
            ),
            reportedError: .invalidResponse(
                reason: "Unrecognized stream error code new_code: [REDACTED]"
            )
        ),
        RedactionCase(
            credential: "test-secret-123",
            providerError: .invalidRequest(message: "max_tokens: too large"),
            reportedError: .invalidRequest(message: "max_tokens: too large")
        ),
        RedactionCase(
            credential: "test-secret-123",
            providerError: .invalidRequest(message: nil),
            reportedError: .invalidRequest(message: nil)
        ),
        RedactionCase(
            credential: "test-secret-123",
            providerError: .serviceUnavailable(statusCode: 500, retryAfter: nil),
            reportedError: .serviceUnavailable(statusCode: 500, retryAfter: nil)
        ),
        RedactionCase(
            credential: "test-secret-123 ",
            providerError: .invalidRequest(message: "Key test-secret-123 is malformed."),
            reportedError: .invalidRequest(message: "Key [REDACTED] is malformed.")
        ),
        RedactionCase(
            credential: "test-secret-123\n",
            providerError: .invalidRequest(message: "Key test-secret-123 is malformed."),
            reportedError: .invalidRequest(message: "Key [REDACTED] is malformed.")
        ),
        RedactionCase(
            credential: "",
            providerError: .invalidRequest(message: "Bad request."),
            reportedError: .invalidRequest(message: "Bad request.")
        ),
        RedactionCase(
            credential: " ",
            providerError: .invalidRequest(message: "Bad request."),
            reportedError: .invalidRequest(message: "Bad request.")
        ),
    ] as [RedactionCase]

    /// 驗證交出 `.finished` 後不再處理後續事件與第二則 SSE 事件，串流正常結束
    ///
    /// - Note: mapper 每次都回傳 `[.textDelta("Hel"), .finished, .textDelta("lo")]`
    /// - Note: `.textDelta("lo")` 與第二則 SSE 事件都不應被處理
    @Test(.timeLimit(.minutes(1)))
    func makeStream_一則事件回傳文字結束與文字_交出到結束事件為止且不再讀取() async {
        // Given
        let completion = LKAIChatCompletion(
            finishReason: .completed,
            usage: nil,
            respondingModel: nil
        )
        let expectedEvents: [LKAIChatStreamEvent] = [.textDelta("Hel"), .finished(completion)]
        let counter = CallCounter()
        let provider = MockProvider(credential: LKAIAPIKey("test-key")) {
            MockMapper(completion: completion, counter: counter)
        }

        // When
        let outcome = await collectOutcome(of: provider.makeStream(for: validRequest))

        // Then
        #expect(outcome.events == expectedEvents)
        #expect(outcome.error == nil)
        #expect(counter.count == 1)
    }

    // spectra-scenario: chat-client / Redact the credential in the text of an error
    // spectra-scenario: chat-client / Redact the credential in the text of an error / redacted errors
    /// 驗證供應商回報的錯誤文字含有憑證時，App 收到的錯誤把每一處都換成 `[REDACTED]`；
    /// 先交出的回答文字即使含有憑證也不改
    ///
    /// - Parameter testCase: 一列範例：client 的憑證、供應商回報的錯誤與 App 收到的錯誤
    /// - Note: 沒有憑證的文字、沒有文字的錯誤，以及憑證是空字串時，錯誤不變
    @Test(
        .timeLimit(.minutes(1)),
        arguments: LKAIServerSentEventChatStreamingTests.redactionCases
    )
    func makeStream_供應商的錯誤文字含憑證_遮蔽錯誤而不改回答(testCase: RedactionCase) async {
        // Given
        let answer = "Key test-secret-123"
        let provider = MockProvider(credential: LKAIAPIKey(testCase.credential)) {
            FailingMapper(answer: answer, error: testCase.providerError)
        }

        // When
        let outcome = await collectOutcome(of: provider.makeStream(for: validRequest))

        // Then
        #expect(outcome.events == [.textDelta(answer)])
        #expect(outcome.error == testCase.reportedError)
    }
}

// MARK: - Nested Types

extension LKAIServerSentEventChatStreamingTests {

    /// 遮蔽憑證範例表的一列：client 的憑證、供應商回報的錯誤，以及 App 收到的錯誤
    struct RedactionCase: Sendable {

        /// 建立 client 時的憑證
        let credential: String

        /// 供應商回報、還沒有遮蔽的錯誤
        let providerError: LKAIError

        /// 預期 App 收到的錯誤
        let reportedError: LKAIError
    }

    /// 迭代完一條串流後的結果：收到的全部事件，以及串流丟出的錯誤
    struct Outcome {

        /// 依收到的順序排列的全部事件
        let events: [LKAIChatStreamEvent]

        /// 串流丟出的錯誤；正常結束時為 nil
        let error: LKAIError?
    }

    /// 記錄 mapper 被呼叫幾次；供應商必須是 `Sendable`，計數放在這裡，以 `Mutex` 保護
    final class CallCounter: Sendable {

        /// 以 `Mutex` 保護的計數值
        private let value = Mutex(0)

        /// mapper 目前被呼叫的次數
        var count: Int {
            value.withLock { $0 }
        }

        /// 把呼叫次數加一
        func increment() {
            value.withLock { $0 += 1 }
        }
    }

    /// 假的 HTTP client：不連網，固定回傳狀態碼 200 與兩則 SSE 事件的逐行內容
    struct MockHTTPClient: LKAIHTTPClientProtocol {

        /// 送出請求，回傳帶著固定逐行內容的回應；請求的內容不檢查
        ///
        /// - Parameter request: 要送出的請求，不檢查內容
        /// - Returns: 狀態碼 200、沒有標頭，逐行內容是 `data: first`、空行、`data: second`、空行
        func fetch(_ request: URLRequest) async throws(LKAIError) -> LKAIHTTPResponse {
            let (stream, continuation) = AsyncThrowingStream<String, any Error>.makeStream()
            continuation.yield("data: first")
            continuation.yield("")
            continuation.yield("data: second")
            continuation.yield("")
            continuation.finish()
            return LKAIHTTPResponse(
                statusCode: 200,
                headers: [:],
                lines: LKAIHTTPLines(stream)
            )
        }
    }

    /// 假的 mapper：每處理一則 SSE 事件計數加一，固定回傳一段文字、結束事件與另一段文字
    struct MockMapper: LKAIServerSentEventMapping {

        /// 結束事件的內容
        let completion: LKAIChatCompletion

        /// 記錄呼叫次數的計數
        let counter: CallCounter

        /// 處理一則 SSE 事件，固定回傳一段文字、結束事件與另一段文字
        ///
        /// - Parameter event: 剛解析出的 SSE 事件，內容不檢查
        /// - Returns: `[.textDelta("Hel"), .finished(completion), .textDelta("lo")]`
        /// - Throws: 不會丟出
        func handle(_ event: LKAIServerSentEvent) throws(LKAIError) -> [LKAIChatStreamEvent] {
            counter.increment()
            return [.textDelta("Hel"), .finished(completion), .textDelta("lo")]
        }
    }

    /// 先交出一段文字、再失敗的假 mapper：第一則 SSE 事件交出文字，第二則丟出指定的錯誤
    struct FailingMapper: LKAIServerSentEventMapping {

        /// 第一則 SSE 事件交出的文字
        let answer: String

        /// 第二則 SSE 事件丟出的錯誤
        let error: LKAIError

        /// 是否已經交出文字
        var hasAnswered = false

        /// 第一次呼叫交出文字，之後丟出指定的錯誤
        ///
        /// - Parameter event: 剛解析出的 SSE 事件，內容不檢查
        /// - Returns: 只有一段文字
        /// - Throws: 已經交出文字時丟出 `error`
        mutating func handle(
            _ event: LKAIServerSentEvent
        ) throws(LKAIError) -> [LKAIChatStreamEvent] {
            guard !hasAnswered else {
                throw error
            }
            hasAnswered = true
            return [.textDelta(answer)]
        }
    }

    /// 假的供應商：HTTP client 是假的，憑證與 mapper 由測試指定，網址與錯誤分類是固定的
    struct MockProvider: LKAIServerSentEventChatStreaming {

        /// 送出請求的假 HTTP client
        let httpClient: any LKAIHTTPClientProtocol = MockHTTPClient()

        /// 建立 client 時的憑證
        let credential: LKAIAPIKey

        /// 每條串流建立一份 mapper 的 closure
        let makeMapper: @Sendable () -> any LKAIServerSentEventMapping

        /// 以固定的網址組出請求，不依對話請求的內容改變網址
        ///
        /// - Parameter request: 要送出的對話請求，不影響網址
        /// - Returns: 指向假網址的請求
        /// - Throws: 網址無法建立時丟出 `invalidRequest`
        func makeURLRequest(for request: LKAIChatRequest) throws(LKAIError) -> URLRequest {
            guard let url = URL(string: "https://example.com") else {
                throw .invalidRequest(message: "invalid test URL")
            }
            return URLRequest(url: url)
        }

        /// 假的供應商不分類錯誤回應，讓共同流程改用狀態碼的預設分類
        ///
        /// - Parameters:
        ///   - statusCode: 回應的 HTTP 狀態碼
        ///   - headers: 回應標頭
        ///   - body: 錯誤內容
        /// - Returns: 一律為 nil
        func httpError(
            statusCode: Int,
            headers: [String: String],
            body: String
        ) -> LKAIError? {
            nil
        }

        /// 建立一份新的假 mapper
        ///
        /// - Returns: 測試指定的 mapper
        func makeEventMapper() -> any LKAIServerSentEventMapping {
            makeMapper()
        }
    }
}

// MARK: - Computed Properties

private extension LKAIServerSentEventChatStreamingTests {

    /// 通過共同流程檢查的最小請求
    var validRequest: LKAIChatRequest {
        LKAIChatRequest(
            model: "test-model",
            messages: [LKAIMessage(role: .user, text: "Hi")],
            maxOutputTokens: 16
        )
    }
}

// MARK: - Private Method

private extension LKAIServerSentEventChatStreamingTests {

    /// 逐一收下串流交出的事件，並記下串流是正常結束還是丟出了錯誤
    ///
    /// - Parameter stream: 要迭代的串流
    /// - Returns: 收到的全部事件，以及串流丟出的錯誤；正常結束時錯誤為 nil
    func collectOutcome(of stream: LKAIChatStream) async -> Outcome {
        var events: [LKAIChatStreamEvent] = []
        var actualError: LKAIError?
        do {
            for try await event in stream {
                events.append(event)
            }
        } catch {
            actualError = error
        }
        return Outcome(events: events, error: actualError)
    }
}
