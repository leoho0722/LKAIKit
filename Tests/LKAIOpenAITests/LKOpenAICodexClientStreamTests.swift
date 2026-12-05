//
//  LKOpenAICodexClientStreamTests.swift
//  LKAIOpenAITests
//
//  Created by Leo Ho on 2026/12/5.
//

import LKAICore
import LKAITestSupport
import Testing

@testable import LKAIOpenAI

/// `LKOpenAICodexClient` 串流事件對應的單元測試，以固定的 Codex 端點 SSE 內容驗證，不連網
struct LKOpenAICodexClientStreamTests {

    // spectra-scenario: codex-provider / Map a stream recorded from the Codex endpoint
    /// 驗證 Codex 端點的串流交出文字 "OK" 與完成事件，完成事件的模型是 `gpt-6-luna`，`response.metadata` 不產生事件
    ///
    /// - Note: 完成事件的用量是輸入 23、快取輸入 0、輸出 5、推理輸出 0；其他事件都不產生事件
    /// - Note: 完成事件的模型與請求、`response.created` 的模型都是 `gpt-6-luna`，所以這個情境看不出模型取自哪裡
    /// - Note: 區分來源由 `LKOpenAIClientStreamTests` 的模型測試負責，兩家共用同一個 mapper
    @Test(.timeLimit(.minutes(1)))
    func stream_Codex端點的串流_交出文字與帶模型及用量的完成事件() async {
        // Given
        let client = LKOpenAICodexClientTestSupport.makeClient(events: [
            .responseCreated(),
            .responseInProgress(),
            .responseMetadata(),
            .outputItemAdded(),
            .contentPartAdded(),
            .outputTextDelta("OK"),
            .outputTextDone(),
            .contentPartDone(),
            .outputItemDone(),
            .responseCompleted(
                model: "gpt-6-luna",
                usage: #"{"input_tokens":23,"input_tokens_details":{"cached_tokens":0},"output_tokens":5,"output_tokens_details":{"reasoning_tokens":0},"total_tokens":28}"#
            ),
        ])
        let expectedEvents: [LKAIChatStreamEvent] = [
            .textDelta("OK"),
            .finished(
                LKAIChatCompletion(
                    finishReason: .completed,
                    usage: LKAIUsage(
                        inputTokens: 23,
                        outputTokens: 5,
                        cachedInputTokens: 0,
                        reasoningOutputTokens: 0
                    ),
                    respondingModel: "gpt-6-luna"
                )
            ),
        ]

        // When
        let outcome = await LKAIChatClientProtocolTestSupport.collectOutcome(
            from: client,
            request: LKOpenAICodexClientTestSupport.validRequest
        )

        // Then
        #expect(outcome.events == expectedEvents)
        #expect(outcome.error == nil)
    }

    // spectra-scenario: codex-provider / Map an answer that reached the output limit
    /// 驗證回應以輸出上限未完成時，非串流呼叫的結果文字是空字串，結束原因是輸出上限
    ///
    /// - Note: 串流中沒有任何文字事件；`response.metadata` 不產生事件，由串流情境的整串事件比對一併驗證
    @Test(.timeLimit(.minutes(1)))
    func invoke_回應以輸出上限未完成_結果文字為空且結束原因為輸出上限() async throws {
        // Given
        let client = LKOpenAICodexClientTestSupport.makeClient(events: [
            .responseCreated(),
            .responseInProgress(),
            .responseMetadata(),
            .responseIncomplete(reason: "max_output_tokens"),
        ])

        // When
        let response = try await client.invoke(LKOpenAICodexClientTestSupport.validRequest)

        // Then
        #expect(response.text == "")
        #expect(response.completion.finishReason == .maxOutputTokens)
    }
}
