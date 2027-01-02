//
//  LKAIChatProviderTests.swift
//  LKAIKitCLITests
//
//  Created by Leo Ho on 2026/11/23.
//

import Foundation
import LKAIKit
import Testing

@testable import LKAIKitCLI

/// `LKAIChatProvider` 的單元測試：`--provider` 的值、對應的 client 與讀取金鑰的環境變數名稱
struct LKAIChatProviderTests {

    // spectra-scenario: cli-chat / Map the provider to its client
    // spectra-scenario: cli-chat / Map the provider to its client / provider values
    /// 驗證每個供應商建立出範例表的 client：型別正確，`description` 就是範例表的字串，
    /// 而且不含傳入的金鑰
    ///
    /// - Parameter testCase: 一列範例：供應商、client 型別的判斷，以及 client 的 `description`
    /// - Note: 建立 client 只用 `URLSession(configuration: .ephemeral)`，不會送出請求
    /// - Note: `description` 與範例表逐字相同，所以也確認了 Anthropic 不開拒答備援、
    ///   OpenAI 與 Gemini 不保存回應
    @Test(arguments: [
        ProviderCase(
            provider: .anthropic,
            isExpectedClient: { $0 is LKAnthropicClient },
            expectedDescription: "LKAnthropicClient(refusalFallback: disabled)"
        ),
        ProviderCase(
            provider: .openai,
            isExpectedClient: { $0 is LKOpenAIClient },
            expectedDescription: "LKOpenAIClient(shouldStoreResponses: false)"
        ),
        ProviderCase(
            provider: .google,
            isExpectedClient: { $0 is LKGeminiClient },
            expectedDescription: "LKGeminiClient(shouldStoreResponses: false)"
        ),
    ])
    func makeClient_各供應商_建立範例表的client且描述不含金鑰(testCase: ProviderCase) {
        // Given
        let apiKey = "sk-test-secret-key"
        let urlSession = URLSession(configuration: .ephemeral)

        // When
        let client = testCase.provider.makeClient(
            credential: .apiKey(LKAIAPIKey(apiKey)),
            urlSession: urlSession
        )

        // Then
        let description = String(describing: client)
        #expect(testCase.isExpectedClient(client))
        #expect(description == testCase.expectedDescription)
        #expect(!description.contains(apiKey))
    }

    // spectra-scenario: cli-chat / Choose the Anthropic credential
    /// 驗證 Anthropic 的憑證依種類放進對應的請求標頭，另一個標頭沒有值：
    /// 放錯標頭時服務不接受，而且從 client 的型別與描述看不出來
    ///
    /// - Parameter testCase: 一列範例：憑證與預期的兩個標頭
    @Test(arguments: [
        CredentialHeaderCase(
            credential: .apiKey(LKAIAPIKey("sk-env")),
            expectedAPIKeyHeader: "sk-env",
            expectedAuthorizationHeader: nil
        ),
        CredentialHeaderCase(
            credential: .accessToken(LKAIAPIKey("token-env")),
            expectedAPIKeyHeader: nil,
            expectedAuthorizationHeader: "Bearer token-env"
        ),
    ])
    func makeClient_anthropic的兩種憑證_放進對應的請求標頭(testCase: CredentialHeaderCase) throws {
        // Given
        let request = LKAIChatRequest(
            model: "x",
            messages: [LKAIMessage(role: .user, text: "hi")],
            maxOutputTokens: 1
        )

        // When
        let client = LKAIChatProvider.anthropic.makeClient(
            credential: testCase.credential,
            urlSession: URLSession(configuration: .ephemeral)
        )

        // Then
        let anthropicClient = try #require(client as? LKAnthropicClient)
        let urlRequest = try anthropicClient.makeURLRequest(for: request)
        #expect(
            urlRequest.value(forHTTPHeaderField: "x-api-key") == testCase.expectedAPIKeyHeader
        )
        #expect(
            urlRequest.value(forHTTPHeaderField: "Authorization")
                == testCase.expectedAuthorizationHeader
        )
    }

    /// 驗證只有 Anthropic 有 access token 的環境變數，名稱是 `LKAI_ANTHROPIC_ACCESS_TOKEN`
    ///
    /// - Parameters:
    ///   - provider: 供應商
    ///   - expectedName: 預期的環境變數名稱；沒有時為 nil
    /// - Note: `run-tests.sh` 的 `clear_test_environment` 以 `LKAI_<名稱>_ACCESS_TOKEN` 的樣式清除它
    @Test(arguments: [
        (.anthropic, "LKAI_ANTHROPIC_ACCESS_TOKEN"),
        (.openai, nil),
        (.google, nil),
    ] as [(LKAIChatProvider, String?)])
    func accessTokenEnvironmentName_各供應商_只有anthropic有值(
        provider: LKAIChatProvider,
        expectedName: String?
    ) {
        // Given

        // When
        let actualName = provider.accessTokenEnvironmentName

        // Then
        #expect(actualName == expectedName)
    }

    // spectra-scenario: cli-chat / Read the environment variable of the selected provider
    // spectra-scenario: cli-chat / Read the environment variable of the selected provider / environment variables
    /// 驗證每個供應商讀取金鑰的環境變數名稱，與範例表「environment variables」逐字相同
    ///
    /// - Parameters:
    ///   - provider: 供應商
    ///   - expectedName: 範例表列出的環境變數名稱
    /// - Note: 這裡只測對照表；依供應商讀環境變數的行為由 `LKAIChatInputTests` 測
    @Test(arguments: [
        (.anthropic, "LKAI_ANTHROPIC_API_KEY"),
        (.openai, "LKAI_OPENAI_API_KEY"),
        (.google, "LKAI_GEMINI_API_KEY"),
    ] as [(LKAIChatProvider, String)])
    func apiKeyEnvironmentName_各供應商_是範例表的環境變數名稱(
        provider: LKAIChatProvider,
        expectedName: String
    ) {
        // Given

        // When
        let actualName = provider.apiKeyEnvironmentName

        // Then
        #expect(actualName == expectedName)
    }

    /// 驗證每個供應商讀取金鑰的環境變數名稱都符合 `LKAI_<名稱>_API_KEY`；
    /// 新增供應商而名稱不符合樣式時，用這個測試提醒要補的地方
    ///
    /// - Parameter provider: 供應商
    /// - Note: 樣式 `/^LKAI_[A-Za-z0-9_]*_API_KEY$/` 和 `run-tests.sh` 的 `clear_test_environment`
    ///   清除憑證的 sed 樣式 `LKAI_[A-Za-z0-9_]*_API_KEY` 相同，符合樣式的名稱不必另外處理
    /// - Note: 名稱一定不能符合樣式時，在這裡加例外，並同步修改 `.github/scripts/release/tests/run-tests.sh` 的
    ///   `clear_test_environment`、`.github/scripts/release/tests/test-run-tests.sh` 兩個測試的
    ///   變數清單，以及 continuous-integration、release-automation 兩份 spec 的憑證規則：
    ///   它們以 `LKAI_*_API_KEY` 樣式清除或禁止設定憑證
    @Test(arguments: LKAIChatProvider.allCases)
    func apiKeyEnvironmentName_各供應商_符合命名樣式(provider: LKAIChatProvider) {
        // Given
        let pattern = /^LKAI_[A-Za-z0-9_]*_API_KEY$/

        // When
        let name = provider.apiKeyEnvironmentName

        // Then
        #expect(
            name.wholeMatch(of: pattern) != nil,
            """
            \(name) 不符合 LKAI_<名稱>_API_KEY；加入例外名稱時，要同步修改 \
            run-tests.sh 的 clear_test_environment、test-run-tests.sh 兩個測試的變數清單，\
            以及 continuous-integration、release-automation 兩份 spec 的憑證規則
            """
        )
    }

    /// 驗證行程測試的環境移除每個供應商讀取金鑰的環境變數：移除後不含任何一家的變數，
    /// 其餘的變數保留
    ///
    /// - Note: 傳入的環境含 `allCases` 每家的 `credentialEnvironmentNames`，也含已知的變數名稱
    ///   （字面值）和一個無關的 `PATH`；預期的結果寫成字面值，不從 `allCases` 算
    /// - Note: `LKAICommandTestSupport.defaultEnvironment` 以這個規則移除目前行程環境變數裡的金鑰；
    ///   新增供應商時，環境變數名稱不必符合 `LKAI_*_API_KEY`，這個測試仍然會涵蓋它
    @Test
    func removingProviderCredentials_環境含每家供應商的環境變數_移除後不含任何一家且保留其他變數() {
        // Given
        var environment = ["PATH": "/usr/bin"]
        for provider in LKAIChatProvider.allCases {
            for name in provider.credentialEnvironmentNames {
                environment[name] = "sk-should-not-leak"
            }
        }
        for name in [
            "LKAI_ANTHROPIC_API_KEY",
            "LKAI_ANTHROPIC_ACCESS_TOKEN",
            "LKAI_OPENAI_API_KEY",
            "LKAI_GEMINI_API_KEY",
        ] {
            environment[name] = "sk-should-not-leak"
        }

        // When
        let actualEnvironment = LKAICommandTestSupport.removingProviderCredentials(
            from: environment
        )

        // Then
        #expect(actualEnvironment == ["PATH": "/usr/bin"])
    }

    // spectra-scenario: cli-chat / Map the provider to its client
    // spectra-scenario: cli-chat / Map the provider to its client / provider values
    /// 驗證 `--provider` 的值對應到供應商：`anthropic`、`openai`、`google` 各對應一個，
    /// 其他寫法（含大小寫不同與 `gemini`）都不是供應商
    ///
    /// - Parameter testCase: 一列範例：`--provider` 的值與預期的供應商，不是供應商時為 nil
    /// - Note: 這是回歸防護：往後若 `rawValue` 的轉換改成手寫，或 `--provider` 開始接受別的寫法
    ///   （例如大小寫不同、`gemini`），這個測試會失敗
    @Test(arguments: [
        RawValueCase(rawValue: "anthropic", expectedProvider: .anthropic),
        RawValueCase(rawValue: "openai", expectedProvider: .openai),
        RawValueCase(rawValue: "google", expectedProvider: .google),
        RawValueCase(rawValue: "gemini", expectedProvider: nil),
        RawValueCase(rawValue: "OpenAI", expectedProvider: nil),
        RawValueCase(rawValue: "", expectedProvider: nil),
    ])
    func init_rawValue_三個值對應到供應商且其他值為nil(testCase: RawValueCase) {
        // Given

        // When
        let actualProvider = LKAIChatProvider(rawValue: testCase.rawValue)

        // Then
        #expect(actualProvider == testCase.expectedProvider)
    }

    /// 驗證 `allCases` 正好是三個供應商，順序是 `anthropic`、`openai`、`google`
    ///
    /// - Note: 這是回歸防護：往後若 `allCases` 改成手寫，或改了宣告順序，這個測試會失敗
    /// - Note: 新增供應商時這個測試會失敗，提醒要一併補上環境變數與 client 的對應
    @Test
    func allCases_列出全部供應商_正好是三個且依宣告順序() {
        // Given

        // When
        let actualProviders = LKAIChatProvider.allCases

        // Then
        #expect(actualProviders == [.anthropic, .openai, .google])
    }
}

// MARK: - Nested Types

extension LKAIChatProviderTests {

    /// 建立 client 的一列範例：供應商、client 型別的判斷，以及 client 的 `description`
    struct ProviderCase: Sendable {

        /// 要建立 client 的供應商
        let provider: LKAIChatProvider

        /// 判斷建立出的 client 是不是預期的型別
        let isExpectedClient: @Sendable (any LKAIChatClientProtocol) -> Bool

        /// 預期的 `String(describing:)` 結果
        let expectedDescription: String
    }

    /// Anthropic 請求標頭的一列範例：憑證，以及兩個標頭預期的值
    struct CredentialHeaderCase: Sendable {

        /// 要交給 client 的憑證
        let credential: LKAIChatCredential

        /// 預期的 `x-api-key`；不該有時為 nil
        let expectedAPIKeyHeader: String?

        /// 預期的 `Authorization`；不該有時為 nil
        let expectedAuthorizationHeader: String?
    }

    /// `rawValue` 轉換的一列範例：`--provider` 的值，以及預期的供應商
    struct RawValueCase: Sendable {

        /// `--provider` 的值
        let rawValue: String

        /// 預期的供應商；不是供應商時為 nil
        let expectedProvider: LKAIChatProvider?
    }
}
