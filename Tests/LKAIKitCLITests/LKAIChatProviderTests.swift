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

/// `LKAIChatProvider` 的單元測試：`--provider` 的值、對應的 client、讀取金鑰的環境變數名稱，
/// 以及金鑰的檢查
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
        ProviderCase(
            provider: .codex,
            isExpectedClient: { $0 is LKOpenAICodexClient },
            expectedDescription: "LKOpenAICodexClient()"
        ),
    ])
    func makeClient_各供應商_建立範例表的client且描述不含金鑰(testCase: ProviderCase) {
        // Given
        let apiKey = "sk-test-secret-key"
        let urlSession = URLSession(configuration: .ephemeral)

        // When
        let client = testCase.provider.makeClient(apiKey: apiKey, urlSession: urlSession)

        // Then
        let description = String(describing: client)
        #expect(testCase.isExpectedClient(client))
        #expect(description == testCase.expectedDescription)
        #expect(!description.contains(apiKey))
    }

    // spectra-scenario: cli-chat / Check the expiration of the Codex access token
    // spectra-scenario: cli-chat / Check the expiration of the Codex access token / access token expiry
    // spectra-scenario: cli-chat / Reject a token that expires within 5 minutes
    // spectra-scenario: cli-chat / Reject a token that expires within 5 minutes / expiry margin
    /// 驗證只有供應商是 codex，而且 access token 的到期時間不晚於 `now` 加 5 分鐘（300 秒，
    /// 剛好相等也算）時，丟出帶到期時間的 `expiredCodexAccessToken`；其他供應商，以及到期時間
    /// 晚於 `now` 加 5 分鐘或沒有到期時間的 codex token，都不丟出
    ///
    /// - Parameter testCase: 一列範例：供應商、token 與 `now`，以及預期丟出的錯誤
    /// - Note: 前 14 列的結果不因 5 分鐘的緩衝改變：四家供應商各搭配三種 token 共 12 列，
    ///   再加兩列 codex：`exp` 與 `now` 都是 1，以及 `exp` 與 `now` 都是 4102444800
    /// - Note: token 的 `exp` 是 1（1970-01-01T00:00:01Z）與 4102444800（2100-01-01T00:00:00Z），
    ///   前 12 列的 `now` 固定在 2001-09-09（1_000_000_000），介於兩者之間，結果不受執行時間影響
    /// - Note: 最後三列是 spec 的 expiry margin 範例表：`now` 比 `exp` 早 299、300、301 秒，
    ///   前兩列要拒絕、第三列要接受；由 300 秒那一列把關邊界（剛好相等也拒絕），
    ///   299 與 301 秒兩列把關緩衝正好是 300 秒，不是別的值
    /// - Note: 最後三列的 `now` 在 2099 年，晚於執行時間，所以實作忽略 `now`（改用 `Date()`）時
    ///   也會失敗
    /// - Note: 期望的到期時間寫字面值，不用受測的程式算出來
    @Test(arguments: [
        CredentialCase(
            provider: .anthropic,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .anthropic,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .anthropic,
            token: "codex-test-token",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .openai,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .openai,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .openai,
            token: "codex-test-token",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .google,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .google,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .google,
            token: "codex-test-token",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .codex,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: .expiredCodexAccessToken(expiration: Date(timeIntervalSince1970: 1))
        ),
        CredentialCase(
            provider: .codex,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .codex,
            token: "codex-test-token",
            now: Date(timeIntervalSince1970: 1_000_000_000),
            expectedError: nil
        ),
        CredentialCase(
            provider: .codex,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln",
            now: Date(timeIntervalSince1970: 1),
            expectedError: .expiredCodexAccessToken(expiration: Date(timeIntervalSince1970: 1))
        ),
        CredentialCase(
            provider: .codex,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln",
            now: Date(timeIntervalSince1970: 4_102_444_800),
            expectedError: .expiredCodexAccessToken(
                expiration: Date(timeIntervalSince1970: 4_102_444_800)
            )
        ),
        CredentialCase(
            provider: .codex,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln",
            now: Date(timeIntervalSince1970: 4_102_444_501),
            expectedError: .expiredCodexAccessToken(
                expiration: Date(timeIntervalSince1970: 4_102_444_800)
            )
        ),
        CredentialCase(
            provider: .codex,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln",
            now: Date(timeIntervalSince1970: 4_102_444_500),
            expectedError: .expiredCodexAccessToken(
                expiration: Date(timeIntervalSince1970: 4_102_444_800)
            )
        ),
        CredentialCase(
            provider: .codex,
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln",
            now: Date(timeIntervalSince1970: 4_102_444_499),
            expectedError: nil
        ),
    ])
    func validateCredential_供應商與token的到期時間_只有codex不晚於now加5分鐘的被拒絕(
        testCase: CredentialCase
    ) {
        // Given
        let credential = LKAIAPIKey(testCase.token)
        var actualError: LKAIChatInputError?

        // When
        do {
            try testCase.provider.validateCredential(credential, now: testCase.now)
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError == testCase.expectedError)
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
        (.codex, "LKAI_CODEX_ACCESS_TOKEN"),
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

    /// 驗證每個供應商讀取金鑰的環境變數名稱，不是符合 `LKAI_<名稱>_API_KEY`，
    /// 就是在測試內的例外清單裡；新增供應商而名稱不符合樣式時，用這個測試提醒要補的地方
    ///
    /// - Parameter provider: 供應商
    /// - Note: 樣式 `/^LKAI_[A-Za-z0-9_]*_API_KEY$/` 和 `run-tests.sh` 的 `clear_test_environment`
    ///   清除憑證的 sed 樣式 `LKAI_[A-Za-z0-9_]*_API_KEY` 相同，符合樣式的名稱不必另外處理
    /// - Note: 例外清單目前只有 `LKAI_CODEX_ACCESS_TOKEN`，它是 access token，不是 API 金鑰
    /// - Note: 加入例外名稱時，要同步修改 `.github/scripts/release/tests/run-tests.sh` 的
    ///   `clear_test_environment`、`.github/scripts/release/tests/test-run-tests.sh` 兩個測試的
    ///   變數清單，以及 continuous-integration、release-automation 兩份 spec 的憑證規則：
    ///   它們以 `LKAI_*_API_KEY` 樣式加上逐一列出的例外，清除或禁止設定憑證
    @Test(arguments: LKAIChatProvider.allCases)
    func apiKeyEnvironmentName_各供應商_符合命名樣式或在例外清單中(provider: LKAIChatProvider) {
        // Given
        let pattern = /^LKAI_[A-Za-z0-9_]*_API_KEY$/
        let exceptions = ["LKAI_CODEX_ACCESS_TOKEN"]

        // When
        let name = provider.apiKeyEnvironmentName

        // Then
        let isAllowed = name.wholeMatch(of: pattern) != nil || exceptions.contains(name)
        #expect(
            isAllowed,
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
    /// - Note: 傳入的環境含 `allCases` 每家的 `apiKeyEnvironmentName`，也含四家已知的變數名稱
    ///   （字面值）和一個無關的 `PATH`；預期的結果寫成字面值，不從 `allCases` 算
    /// - Note: `LKAICommandTestSupport.defaultEnvironment` 以這個規則移除目前行程環境變數裡的金鑰；
    ///   新增供應商時，環境變數名稱不必符合 `LKAI_*_API_KEY`，這個測試仍然會涵蓋它
    @Test
    func removingProviderCredentials_環境含每家供應商的環境變數_移除後不含任何一家且保留其他變數() {
        // Given
        var environment = ["PATH": "/usr/bin"]
        for provider in LKAIChatProvider.allCases {
            environment[provider.apiKeyEnvironmentName] = "sk-should-not-leak"
        }
        for name in [
            "LKAI_ANTHROPIC_API_KEY",
            "LKAI_OPENAI_API_KEY",
            "LKAI_GEMINI_API_KEY",
            "LKAI_CODEX_ACCESS_TOKEN",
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
    /// 驗證 `--provider` 的值對應到供應商：`anthropic`、`openai`、`google`、`codex` 各對應一個，
    /// 其他寫法（含大小寫不同與 `gemini`）都不是供應商
    ///
    /// - Parameter testCase: 一列範例：`--provider` 的值與預期的供應商，不是供應商時為 nil
    /// - Note: 這是回歸防護：往後若 `rawValue` 的轉換改成手寫，或 `--provider` 開始接受別的寫法
    ///   （例如大小寫不同、`gemini`），這個測試會失敗
    @Test(arguments: [
        RawValueCase(rawValue: "anthropic", expectedProvider: .anthropic),
        RawValueCase(rawValue: "openai", expectedProvider: .openai),
        RawValueCase(rawValue: "google", expectedProvider: .google),
        RawValueCase(rawValue: "codex", expectedProvider: .codex),
        RawValueCase(rawValue: "gemini", expectedProvider: nil),
        RawValueCase(rawValue: "OpenAI", expectedProvider: nil),
        RawValueCase(rawValue: "", expectedProvider: nil),
    ])
    func init_rawValue_四個值對應到供應商且其他值為nil(testCase: RawValueCase) {
        // Given

        // When
        let actualProvider = LKAIChatProvider(rawValue: testCase.rawValue)

        // Then
        #expect(actualProvider == testCase.expectedProvider)
    }

    /// 驗證 `allCases` 正好是四個供應商，順序是 `anthropic`、`openai`、`google`、`codex`
    ///
    /// - Note: 這是回歸防護：往後若 `allCases` 改成手寫，或改了宣告順序，這個測試會失敗
    /// - Note: 新增供應商時這個測試會失敗，提醒要一併補上環境變數、client 的對應，
    ///   以及金鑰的檢查（`validateCredential(_:now:)`）
    @Test
    func allCases_列出全部供應商_正好是四個且依宣告順序() {
        // Given

        // When
        let actualProviders = LKAIChatProvider.allCases

        // Then
        #expect(actualProviders == [.anthropic, .openai, .google, .codex])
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

    /// 檢查金鑰的一列範例：供應商、金鑰與目前時間，以及預期丟出的錯誤
    struct CredentialCase: Sendable {

        /// 要檢查金鑰的供應商
        let provider: LKAIChatProvider

        /// 要檢查的金鑰文字，可能是 JWT，也可能是任意字串
        let token: String

        /// 判斷有沒有到期的目前時間
        let now: Date

        /// 預期丟出的錯誤；預期不丟出時為 nil
        let expectedError: LKAIChatInputError?
    }

    /// `rawValue` 轉換的一列範例：`--provider` 的值，以及預期的供應商
    struct RawValueCase: Sendable {

        /// `--provider` 的值
        let rawValue: String

        /// 預期的供應商；不是供應商時為 nil
        let expectedProvider: LKAIChatProvider?
    }
}
