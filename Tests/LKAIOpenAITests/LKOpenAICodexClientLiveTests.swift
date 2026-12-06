//
//  LKOpenAICodexClientLiveTests.swift
//  LKAIOpenAITests
//
//  Created by Leo Ho on 2026/12/5.
//

import Foundation
import LKAICore
import Testing

@testable import LKAIOpenAI

/// `LKOpenAICodexClient` 對真實 Codex 端點的測試，確認串流與非串流都能得到完成的回答，並標示實際回應的模型
///
/// - Note: 只在設定環境變數 `LKAI_CODEX_ACCESS_TOKEN` 時執行，沒有設定或設成空字串時顯示為略過
/// - Note: 執行方式：`LKAI_CODEX_ACCESS_TOKEN="$(jq -r .tokens.access_token ~/.codex/auth.json)"`
///   `swift test --filter LKOpenAICodexClientLiveTests`
/// - Note: 會連線到真實的 Codex 端點，用的是 ChatGPT 方案的額度，不另外計費
/// - Note: 每次執行送出 3 個請求，`invoke` 與 `stream` 各一個，加上 `effort: .low` 的 `invoke`
/// - Note: access token 只從環境變數讀取，不寫進程式碼，也不放進任何輸出或斷言訊息；測試本身不讀 `~/.codex/auth.json`
struct LKOpenAICodexClientLiveTests {

    // MARK: - Properties

    /// 儲存 access token 的環境變數名稱，給 trait 與測試本體共用
    private static let accessTokenEnvironmentName = "LKAI_CODEX_ACCESS_TOKEN"

    /// 兩個測試共用的請求：要求模型只回一個詞，輸出上限 4096 個 token
    private let request = LKAIChatRequest(
        model: "gpt-6-luna",
        messages: [LKAIMessage(role: .user, text: "Reply with the single word OK.")],
        maxOutputTokens: 4096
    )

    /// 帶 effort 的測試用的請求：內容與 `request` 相同，另外指定這個模型支援的 `effort: .low`
    private let lowEffortRequest = LKAIChatRequest(
        model: "gpt-6-luna",
        messages: [LKAIMessage(role: .user, text: "Reply with the single word OK.")],
        maxOutputTokens: 4096,
        effort: .low
    )

    /// 驗證串流呼叫真實 Codex 端點時，以完成結束，串接出的文字去掉空白後不為空，而且回應的模型不是 nil
    @Test(
        .enabled(if: LKOpenAICodexClientLiveTests.isAccessTokenConfigured),
        .timeLimit(.minutes(2))
    )
    func stream_要求只回一個詞_以完成結束且文字與回應模型都有值() async throws {
        // Given
        let accessToken = try #require(
            ProcessInfo.processInfo.environment[Self.accessTokenEnvironmentName]
        )
        let client = LKOpenAICodexClient(
            accessToken: accessToken,
            urlSession: URLSession(configuration: .ephemeral)
        )
        let expectedFinishReason = LKAIFinishReason.completed
        var text = ""
        var finishReason: LKAIFinishReason?
        var respondingModel: String?

        // When
        for try await event in client.stream(request) {
            switch event {
            case .textDelta(let delta):
                text += delta

            case .finished(let completion):
                finishReason = completion.finishReason
                respondingModel = completion.respondingModel
            }
        }

        // Then
        #expect(finishReason == expectedFinishReason)
        #expect(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        #expect(respondingModel != nil)
    }

    /// 驗證非串流呼叫真實 Codex 端點時，結果以完成結束，文字去掉空白後不為空，而且回應的模型不是 nil
    @Test(
        .enabled(if: LKOpenAICodexClientLiveTests.isAccessTokenConfigured),
        .timeLimit(.minutes(2))
    )
    func invoke_要求只回一個詞_結果以完成結束且文字與回應模型都有值() async throws {
        // Given
        let accessToken = try #require(
            ProcessInfo.processInfo.environment[Self.accessTokenEnvironmentName]
        )
        let client = LKOpenAICodexClient(
            accessToken: accessToken,
            urlSession: URLSession(configuration: .ephemeral)
        )
        let expectedFinishReason = LKAIFinishReason.completed

        // When
        let response = try await client.invoke(request)

        // Then
        #expect(response.completion.finishReason == expectedFinishReason)
        #expect(!response.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        #expect(response.completion.respondingModel != nil)
    }

    /// 驗證以 `effort: .low` 非串流呼叫真實 Codex 端點時，結果以完成結束，而且文字去掉空白後不為空
    @Test(
        .enabled(if: LKOpenAICodexClientLiveTests.isAccessTokenConfigured),
        .timeLimit(.minutes(2))
    )
    func invoke_effort為low_結果以完成結束且文字不為空() async throws {
        // Given
        let accessToken = try #require(
            ProcessInfo.processInfo.environment[Self.accessTokenEnvironmentName]
        )
        let client = LKOpenAICodexClient(
            accessToken: accessToken,
            urlSession: URLSession(configuration: .ephemeral)
        )
        let expectedFinishReason = LKAIFinishReason.completed

        // When
        let response = try await client.invoke(lowEffortRequest)

        // Then
        #expect(response.completion.finishReason == expectedFinishReason)
        #expect(!response.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
}

// MARK: - Private Method

private extension LKOpenAICodexClientLiveTests {

    /// 環境變數是否有設定 access token，沒有設定或設成空字串時整個測試略過
    static var isAccessTokenConfigured: Bool {
        ProcessInfo.processInfo.environment[accessTokenEnvironmentName]?.isEmpty == false
    }
}
