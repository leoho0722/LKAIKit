//
//  LKAIEffortTests.swift
//  LKAICoreTests
//
//  Created by Leo Ho on 2026/12/5.
//

import Testing

@testable import LKAICore

/// `LKAIEffort` 的單元測試
struct LKAIEffortTests {

    // spectra-scenario: chat-client / List the effort levels
    // spectra-scenario: chat-client / List the effort levels / effort levels
    /// 驗證 `allCases` 依宣告順序是範例表的七個 case，raw value 也與範例表一致
    @Test
    func allCases_依宣告順序_與範例表的case和rawValue一致() {
        // Given
        let expectedCases: [LKAIEffort] = [
            .noReasoning,
            .minimal,
            .low,
            .medium,
            .high,
            .xhigh,
            .max,
        ]
        let expectedRawValues = ["none", "minimal", "low", "medium", "high", "xhigh", "max"]

        // When
        let cases = LKAIEffort.allCases
        let rawValues = cases.map(\.rawValue)

        // Then
        #expect(cases == expectedCases)
        #expect(rawValues == expectedRawValues)
    }
}
