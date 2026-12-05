//
//  LKOpenAICodexAccessTokenTests.swift
//  LKAIOpenAITests
//
//  Created by Leo Ho on 2026/12/5.
//

import Foundation
import LKAICore
import Testing

@testable import LKAIOpenAI

/// `LKOpenAICodexAccessToken` 的單元測試，access token 都是規格範例表中的假資料，不含任何真實 token
struct LKOpenAICodexAccessTokenTests {

    // spectra-scenario: codex-provider / Read the expiration and the account ID
    // spectra-scenario: codex-provider / Read the expiration and the account ID / access tokens
    /// 驗證每一種 access token 都讀出預期的到期時間與帳號 ID，讀不到的值是 nil，讀取不會失敗
    ///
    /// - Parameter testCase: 一列範例：access token，以及預期的到期時間與帳號 ID
    /// - Note: 預期的到期時間寫成規格表中的 ISO 8601 文字，不用 token 裡的 `exp` 數字算
    /// - Note: 帳號 ID 為 `acct-test-456` 的那一列，payload 的 base64url 文字含 `-` 與 `_`、
    ///   要補一個 `=`：替換或補 `=` 寫錯時讀不出值
    @Test(arguments: [
        AccessTokenCase(
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDAsImh0dHBzOi8vYXBpLm9wZW5haS5jb20vYXV0aCI6eyJjaGF0Z3B0X2FjY291bnRfaWQiOiJhY2N0LXRlc3QtMTIzIn19.c2ln",
            expectedExpiration: "2100-01-01T00:00:00Z",
            expectedAccountID: "acct-test-123"
        ),
        AccessTokenCase(
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln",
            expectedExpiration: "1970-01-01T00:00:01Z",
            expectedAccountID: nil
        ),
        AccessTokenCase(
            token: "eyJhbGciOiJub25lIn0.eyJodHRwczovL2FwaS5vcGVuYWkuY29tL2F1dGgiOnsiY2hhdGdwdF9hY2NvdW50X2lkIjoiYWNjdC10ZXN0LTEyMyJ9fQ.c2ln",
            expectedExpiration: nil,
            expectedAccountID: "acct-test-123"
        ),
        AccessTokenCase(
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOiJzb29uIn0.c2ln",
            expectedExpiration: nil,
            expectedAccountID: nil
        ),
        AccessTokenCase(
            token: "codex-test-token",
            expectedExpiration: nil,
            expectedAccountID: nil
        ),
        AccessTokenCase(
            token: "a.%%%.b",
            expectedExpiration: nil,
            expectedAccountID: nil
        ),
        AccessTokenCase(
            token: "eyJhbGciOiJub25lIn0.c2ln.c2ln",
            expectedExpiration: nil,
            expectedAccountID: nil
        ),
        AccessTokenCase(
            token: "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDAsImh0dHBzOi8vYXBpLm9wZW5haS5jb20vYXV0aCI6eyJjaGF0Z3B0X2FjY291bnRfaWQiOiJhY2N0LXRlc3QtNDU2In0sIm5vdGUiOiI-YWE_In0.c2ln",
            expectedExpiration: "2100-01-01T00:00:00Z",
            expectedAccountID: "acct-test-456"
        ),
    ])
    func init_各種access_token_讀出預期的到期時間與帳號ID(testCase: AccessTokenCase) throws {
        // Given
        let accessToken = LKAIAPIKey(testCase.token)
        let expectedText = testCase.expectedExpiration
        let expectedExpiration = try expectedText.map { try Date($0, strategy: .iso8601) }

        // When
        let token = LKOpenAICodexAccessToken(accessToken)

        // Then
        #expect(token.expiration == expectedExpiration)
        #expect(token.accountID == testCase.expectedAccountID)
    }

    // spectra-scenario: codex-provider / Describe the claims without the token
    /// 驗證 `String(describing:)`、`String(reflecting:)` 與 `dump(_:)` 的文字都不含 token 與帳號 ID
    ///
    /// - Note: `description` 與 `debugDescription` 固定是遮蔽文字，`Mirror` 沒有子項目
    /// - Note: 先確認帳號 ID 讀得到，下面「不含帳號 ID」的檢查才有意義
    @Test
    func description_讀自含帳號ID的token_三種描述都不含token與帳號ID() {
        // Given
        let accessToken = "eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDAsImh0dHBzOi8vYXBpLm9wZW5haS5jb20vYXV0aCI6eyJjaGF0Z3B0X2FjY291bnRfaWQiOiJhY2N0LXRlc3QtMTIzIn19.c2ln"
        let token = LKOpenAICodexAccessToken(LKAIAPIKey(accessToken))
        var dumpedText = ""

        // When
        let describedText = String(describing: token)
        let reflectedText = String(reflecting: token)
        dump(token, to: &dumpedText)
        let mirror = Mirror(reflecting: token)

        // Then
        #expect(token.accountID == "acct-test-123")
        #expect(describedText == "LKOpenAICodexAccessToken(redacted)")
        #expect(reflectedText == "LKOpenAICodexAccessToken(redacted)")
        #expect(mirror.children.isEmpty)
        #expect(!describedText.contains(accessToken))
        #expect(!describedText.contains("acct-test-123"))
        #expect(!reflectedText.contains(accessToken))
        #expect(!reflectedText.contains("acct-test-123"))
        #expect(!dumpedText.contains(accessToken))
        #expect(!dumpedText.contains("acct-test-123"))
    }
}

// MARK: - Nested Types

extension LKOpenAICodexAccessTokenTests {

    /// 「access tokens」範例表的一列：access token，以及預期讀出的到期時間與帳號 ID
    struct AccessTokenCase {

        /// 交給 `LKOpenAICodexAccessToken` 讀取的 access token
        let token: String

        /// 預期的到期時間，寫成規格表中的 ISO 8601 文字；nil 表示讀不到
        let expectedExpiration: String?

        /// 預期的帳號 ID；nil 表示讀不到
        let expectedAccountID: String?
    }
}
