//
//  LKGeminiClientTests.swift
//  LKAIGeminiTests
//
//  Created by Leo Ho on 2026/11/22.
//

import Foundation
import LKAICore
import LKAITestSupport
import Testing

@testable import LKAIGemini

/// `LKGeminiClient` 的單元測試，以 `LKAIMockHTTPClient` 記錄送出的請求，不連網
struct LKGeminiClientTests {

    // MARK: - Properties

    /// 思考等級的範例表，每一列是一個 effort 等級與預期的 `generation_config`
    private static let effortCases = [
        EffortCase(
            effort: .noReasoning,
            expectedGenerationConfig: #"{"max_output_tokens":1024,"thinking_level":"none"}"#
        ),
        EffortCase(
            effort: .minimal,
            expectedGenerationConfig: #"{"max_output_tokens":1024,"thinking_level":"minimal"}"#
        ),
        EffortCase(
            effort: .low,
            expectedGenerationConfig: #"{"max_output_tokens":1024,"thinking_level":"low"}"#
        ),
        EffortCase(
            effort: .medium,
            expectedGenerationConfig: #"{"max_output_tokens":1024,"thinking_level":"medium"}"#
        ),
        EffortCase(
            effort: .high,
            expectedGenerationConfig: #"{"max_output_tokens":1024,"thinking_level":"high"}"#
        ),
        EffortCase(
            effort: .xhigh,
            expectedGenerationConfig: #"{"max_output_tokens":1024,"thinking_level":"xhigh"}"#
        ),
        EffortCase(
            effort: .max,
            expectedGenerationConfig: #"{"max_output_tokens":1024,"thinking_level":"max"}"#
        ),
    ] as [EffortCase]

    // spectra-scenario: gemini-provider / Send a request with a system prompt
    /// 驗證送出有系統指示的請求時，串流與非串流呼叫記錄到的都是對 Interactions API 的 POST，
    /// 帶齊金鑰與內容類型標頭，內容與規格一致
    ///
    /// - Parameter mode: 呼叫方式，串流或非串流
    /// - Note: 內容以 JSON 值比對，不在意鍵的順序
    /// - Note: `NSDictionary` 比對會把 `1` 當成 `true`，
    ///   所以 `stream` 與 `store` 另外用 `JSONDecoder` 確認是 JSON 布林
    @Test(.timeLimit(.minutes(1)), arguments: LKAIChatClientProtocolTestSupport.CallMode.allCases)
    func stream與invoke_有系統指示的請求_送出符合InteractionsAPI的POST請求(
        mode: LKAIChatClientProtocolTestSupport.CallMode
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient()
        mock.finish()
        let client = LKGeminiClient(apiKey: "test-key", httpClient: mock)
        let request = LKAIChatRequest(
            model: "gemini-3.5-flash-lite",
            messages: [LKAIMessage(role: .user, text: "Hi")],
            systemPrompt: "Be brief.",
            maxOutputTokens: 1024
        )
        let expectedURL = "https://generativelanguage.googleapis.com/v1/interactions"
        let expectedBody = try LKAITestJSON.jsonObject(from: #"{"model":"gemini-3.5-flash-lite","system_instruction":"Be brief.","input":[{"type":"user_input","content":[{"type":"text","text":"Hi"}]}],"generation_config":{"max_output_tokens":1024},"stream":true,"store":false}"#)

        // When
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: request,
            mode: mode
        )

        // Then
        let recorded = try #require(mock.requests.first)
        let recordedData = try #require(recorded.httpBody)
        let recordedBody = try LKAITestJSON.jsonObject(from: recordedData)
        #expect(recorded.httpMethod == "POST")
        #expect(recorded.url?.absoluteString == expectedURL)
        #expect(recorded.value(forHTTPHeaderField: "x-goog-api-key") == "test-key")
        #expect(recorded.value(forHTTPHeaderField: "content-type") == "application/json")
        #expect(recordedBody == expectedBody)
        let recordedStreamFlag = try LKAITestJSON.booleanField("stream", in: recordedData)
        let recordedStoreFlag = try LKAITestJSON.booleanField("store", in: recordedData)
        #expect(recordedStreamFlag)
        #expect(!recordedStoreFlag)
    }

    // spectra-scenario: gemini-provider / Omit the system instruction without a system prompt
    /// 驗證請求沒有系統指示時，送出的內容沒有 `system_instruction` 這個鍵
    @Test(.timeLimit(.minutes(1)))
    func stream_沒有系統指示的請求_內容沒有system_instruction鍵() async throws {
        // Given
        let mock = LKAIMockHTTPClient()
        mock.finish()
        let client = LKGeminiClient(apiKey: "test-key", httpClient: mock)

        // When
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKGeminiClientTestSupport.validRequest,
            mode: .stream
        )

        // Then
        let recorded = try #require(mock.requests.first)
        let recordedBody = try LKAITestJSON.jsonObject(from: #require(recorded.httpBody))
        #expect(recordedBody["system_instruction"] == nil)
    }

    // spectra-scenario: gemini-provider / Send the conversation in order
    /// 驗證有多則訊息時，`input` 依序放入每一則的類型與文字，使用者與助理的訊息類型都照原樣對應
    @Test(.timeLimit(.minutes(1)))
    func stream_多則訊息_input依序放入各則的類型與文字() async throws {
        // Given
        let mock = LKAIMockHTTPClient()
        mock.finish()
        let client = LKGeminiClient(apiKey: "test-key", httpClient: mock)
        let request = LKAIChatRequest(
            model: "gemini-3.5-flash-lite",
            messages: [
                LKAIMessage(role: .user, text: "Hi"),
                LKAIMessage(role: .assistant, text: "Hello!"),
                LKAIMessage(role: .user, text: "How are you?"),
            ],
            maxOutputTokens: 1024
        )
        let expectedInput = try LKAITestJSON.jsonFragment(from: #"[{"type":"user_input","content":[{"type":"text","text":"Hi"}]},{"type":"model_output","content":[{"type":"text","text":"Hello!"}]},{"type":"user_input","content":[{"type":"text","text":"How are you?"}]}]"#)

        // When
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: request,
            mode: .stream
        )

        // Then
        let recorded = try #require(mock.requests.first)
        let recordedBody = try LKAITestJSON.jsonObject(from: #require(recorded.httpBody))
        #expect(recordedBody["input"] as? NSObject == expectedInput)
    }

    // spectra-scenario: gemini-provider / Send the effort level as the thinking level
    // spectra-scenario: gemini-provider / Send the effort level as the thinking level / effort levels
    /// 驗證送出有思考等級的請求時，`generation_config` 與範例表該列的值完全相同
    ///
    /// - Parameter testCase: 一列範例：請求帶的思考等級與預期的 `generation_config`
    /// - Note: 比對整個 `generation_config`，多出或少掉任何欄位都會失敗
    @Test(.timeLimit(.minutes(1)), arguments: LKGeminiClientTests.effortCases)
    func stream_指定思考等級的請求_generation_config等於範例表的值(testCase: EffortCase) async throws {
        // Given
        let mock = LKAIMockHTTPClient()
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
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: request,
            mode: .stream
        )

        // Then
        let recorded = try #require(mock.requests.first)
        let recordedBody = try LKAITestJSON.jsonObject(from: #require(recorded.httpBody))
        #expect(recordedBody["generation_config"] as? NSObject == expectedGenerationConfig)
    }

    // spectra-scenario: gemini-provider / Send the effort level as the thinking level
    // spectra-scenario: gemini-provider / Send the effort level as the thinking level / effort levels
    /// 驗證思考等級範例表的等級集合等於 `LKAIEffort` 的全部等級，沒有漏掉任何等級
    ///
    /// - Note: 範例表的預期值依 Gemini 的對應寫成字面值，不從 `allCases` 產生，
    ///   所以新增 `LKAIEffort` 的 case 時不會自動多一列；這個測試會失敗，
    ///   提醒在 `effortCases` 補上那個等級的一列
    @Test
    func effortCases_對照LKAIEffort的每個等級_範例表涵蓋全部等級() {
        // Given
        let expectedEfforts = Set(LKAIEffort.allCases)

        // When
        let actualEfforts = Set(LKGeminiClientTests.effortCases.map(\.effort))

        // Then
        let missingEfforts = expectedEfforts.subtracting(actualEfforts)
        let extraEfforts = actualEfforts.subtracting(expectedEfforts)
        #expect(
            actualEfforts == expectedEfforts,
            "Missing: \(missingEfforts), extra: \(extraEfforts)"
        )
    }

    // spectra-scenario: gemini-provider / Omit the thinking level without an effort level
    /// 驗證請求沒有思考等級時，`generation_config` 只有最多輸出的 token 數，沒有 `thinking_level` 這個鍵
    @Test(.timeLimit(.minutes(1)))
    func stream_沒有思考等級的請求_generation_config只有max_output_tokens() async throws {
        // Given
        let mock = LKAIMockHTTPClient()
        mock.finish()
        let client = LKGeminiClient(apiKey: "test-key", httpClient: mock)
        let expectedGenerationConfig = try LKAITestJSON.jsonFragment(
            from: #"{"max_output_tokens":1024}"#
        )

        // When
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKGeminiClientTestSupport.validRequest,
            mode: .stream
        )

        // Then
        let recorded = try #require(mock.requests.first)
        let recordedBody = try LKAITestJSON.jsonObject(from: #require(recorded.httpBody))
        #expect(recordedBody["generation_config"] as? NSObject == expectedGenerationConfig)
    }

    // spectra-scenario: gemini-provider / Send the storage setting
    // spectra-scenario: gemini-provider / Send the storage setting / storage settings
    /// 驗證每一種回應保存設定送出預期的 `store` 欄位，沒指定時與關閉相同，都是 `false`
    ///
    /// - Parameter testCase: 一列範例：保存設定（nil 表示建立 client 時沒有指定）與預期的 `store` 欄位
    /// - Note: `store` 另外用 `JSONDecoder` 確認是 JSON 布林，不是 `0` 或 `1`
    @Test(
        .timeLimit(.minutes(1)),
        arguments: [
            StorageCase(setting: nil, expectedStore: false),
            StorageCase(setting: false, expectedStore: false),
            StorageCase(setting: true, expectedStore: true),
        ] as [StorageCase]
    )
    func stream_各種回應保存設定_送出預期的store欄位(testCase: StorageCase) async throws {
        // Given
        let mock = LKAIMockHTTPClient()
        mock.finish()
        let client = if let setting = testCase.setting {
            LKGeminiClient(apiKey: "test-key", httpClient: mock, shouldStoreResponses: setting)
        } else {
            LKGeminiClient(apiKey: "test-key", httpClient: mock)
        }

        // When
        _ = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKGeminiClientTestSupport.validRequest,
            mode: .stream
        )

        // Then
        let recorded = try #require(mock.requests.first)
        let recordedData = try #require(recorded.httpBody)
        let recordedStoreFlag = try LKAITestJSON.booleanField("store", in: recordedData)
        // 只要求 stream 也是 JSON 布林，它的值由其他測試確認
        _ = try LKAITestJSON.booleanField("stream", in: recordedData)
        #expect(recordedStoreFlag == testCase.expectedStore)
    }

    // spectra-scenario: gemini-provider / Create a client from a URL session without a storage setting
    /// 驗證以 API 金鑰與 `URLSession` 建立、沒有指定保存設定的 client，`Mirror` 的 `shouldStoreResponses` 是 `false`
    ///
    /// - Note: 送出請求的測試只能經 `package init` 注入替身，驗不到 `public init` 自己的預設值，所以另外檢查這一條
    @Test
    func init_以URLSession建立且沒有保存設定_Mirror的shouldStoreResponses為false() throws {
        // Given
        let client = LKGeminiClient(
            apiKey: "test-key",
            urlSession: URLSession(configuration: .ephemeral)
        )

        // When
        let mirror = Mirror(reflecting: client)

        // Then
        let storageChild = mirror.children.first { $0.label == "shouldStoreResponses" }
        let child = try #require(storageChild)
        let storedValue = child.value as? Bool
        #expect(storedValue == false)
    }

    // spectra-scenario: gemini-provider / Describe a configured client
    /// 驗證已設定金鑰的 client，用 `String(describing:)`、`String(reflecting:)` 與 `dump(_:)` 產生的文字都不含金鑰
    @Test
    func description_已設定金鑰的client_三種描述都不含金鑰() {
        // Given
        let client = LKGeminiClient(
            apiKey: "AQ.secret-123",
            httpClient: LKAIMockHTTPClient()
        )
        var dumpedText = ""

        // When
        let describedText = String(describing: client)
        let reflectedText = String(reflecting: client)
        dump(client, to: &dumpedText)

        // Then
        #expect(!describedText.contains("AQ.secret-123"))
        #expect(!reflectedText.contains("AQ.secret-123"))
        #expect(!dumpedText.contains("AQ.secret-123"))
    }

    // spectra-scenario: gemini-provider / Describe a configured client
    /// 驗證 HTTP 401 回應造成的錯誤，即使 Gemini 的錯誤訊息帶著金鑰，
    /// 用 `String(describing:)` 與 `String(reflecting:)` 產生的文字都不含金鑰
    ///
    /// - Parameter mode: 呼叫方式，串流或非串流
    /// - Note: 只檢查描述不含金鑰，不比對是哪一種錯誤，錯誤的分類由供應商的錯誤對應決定
    @Test(.timeLimit(.minutes(1)), arguments: LKAIChatClientProtocolTestSupport.CallMode.allCases)
    func stream與invoke_HTTP401回應_錯誤描述不含金鑰(
        mode: LKAIChatClientProtocolTestSupport.CallMode
    ) async throws {
        // Given
        let mock = LKAIMockHTTPClient(
            statusCode: 401,
            headers: ["content-type": "application/json"]
        )
        mock.yield(#"{"error":{"message":"API key not valid: AQ.secret-123.","code":"authentication"}}"#)
        mock.finish()
        let client = LKGeminiClient(apiKey: "AQ.secret-123", httpClient: mock)

        // When
        let actualError = await LKAIChatClientProtocolTestSupport.callError(
            on: client,
            request: LKGeminiClientTestSupport.validRequest,
            mode: mode
        )

        // Then
        let error = try #require(actualError)
        #expect(!String(describing: error).contains("AQ.secret-123"))
        #expect(!String(reflecting: error).contains("AQ.secret-123"))
    }
}

// MARK: - Nested Types

extension LKGeminiClientTests {

    /// 回應保存設定範例表的一列：保存設定，以及預期送出的 `store` 欄位
    struct StorageCase {

        /// 建立 client 時傳入的保存設定；nil 表示沒有指定這個參數，用預設值
        let setting: Bool?

        /// 預期的 `store` 欄位
        let expectedStore: Bool
    }

    /// 思考等級範例表的一列：請求帶的思考等級，以及預期的 `generation_config`
    struct EffortCase: Sendable {

        /// 請求帶的思考等級
        let effort: LKAIEffort

        /// 預期的 `generation_config`，一段 JSON 文字，照範例表的值寫
        let expectedGenerationConfig: String
    }
}
