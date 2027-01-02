//
//  LKAIChatProvider.swift
//  LKAIKitCLI
//
//  Created by Leo Ho on 2026/11/23.
//

import Foundation
import LKAIKit

/// `--provider` 可以選的 AI 服務，負責「供應商 → 讀取憑證的環境變數與 client」的對應
///
/// - Note: 新增供應商時先加 case，編譯器會在 `apiKeyEnvironmentName`、`accessTokenEnvironmentName` 與
///   `makeClient` 的窮舉 `switch` 提醒要補上對應
/// - Note: 測試、spec 等其他要改的地方，清單以 `docs/adding-a-provider.md` 第 3 章為準
/// - Note: 不依賴 ArgumentParser，與命令列解析的對接只寫在 `LKAICommand.swift`
enum LKAIChatProvider: String, CaseIterable, Sendable {

    /// Anthropic；`--provider` 的值是 `anthropic`
    case anthropic

    /// OpenAI；`--provider` 的值是 `openai`
    case openai

    /// Google Gemini；`--provider` 的值是 `google`
    case google
}

// MARK: - Computed Properties

extension LKAIChatProvider {

    /// 讀取這個供應商 API 金鑰的環境變數名稱，沒有給 `--apiKey` 時使用
    ///
    /// - Note: 名稱和各家實際 API 測試用的相同，owner 不必為 `lkai` 另外設定環境變數
    var apiKeyEnvironmentName: String {
        switch self {
        case .anthropic:
            "LKAI_ANTHROPIC_API_KEY"

        case .openai:
            "LKAI_OPENAI_API_KEY"

        case .google:
            "LKAI_GEMINI_API_KEY"
        }
    }

    /// 讀取這個供應商 access token 的環境變數名稱；供應商沒有短效的 access token 時為 nil
    ///
    /// - Note: Anthropic 的 access token 以 Workload Identity Federation 換到，發版流程以這個變數傳入
    var accessTokenEnvironmentName: String? {
        switch self {
        case .anthropic:
            "LKAI_ANTHROPIC_ACCESS_TOKEN"

        case .openai, .google:
            nil
        }
    }

    /// 這個供應商會讀取的全部憑證環境變數，API 金鑰在前
    var credentialEnvironmentNames: [String] {
        [apiKeyEnvironmentName] + [accessTokenEnvironmentName].compactMap(\.self)
    }
}

// MARK: - Internal Method

extension LKAIChatProvider {

    /// 以預設設定建立這個供應商的 client
    ///
    /// - Parameters:
    ///   - credential: 這次使用的憑證；種類只影響 Anthropic，其他供應商只有 API 金鑰
    ///   - urlSession: 實際送出請求的 `URLSession`，逾時與連線設定由呼叫端決定
    /// - Returns: 對應供應商的 client；除了憑證與 `URLSession`，其他設定都用預設值：
    ///   Anthropic 不開拒答備援，OpenAI 與 Gemini 不保存回應
    func makeClient(
        credential: LKAIChatCredential,
        urlSession: URLSession
    ) -> any LKAIChatClientProtocol {
        let unredactedCredential = credential.value.unredactedValue
        switch self {
        case .anthropic:
            switch credential {
            case .apiKey:
                return LKAnthropicClient(apiKey: unredactedCredential, urlSession: urlSession)

            case .accessToken:
                return LKAnthropicClient(accessToken: unredactedCredential, urlSession: urlSession)
            }

        case .openai:
            return LKOpenAIClient(apiKey: unredactedCredential, urlSession: urlSession)

        case .google:
            return LKGeminiClient(apiKey: unredactedCredential, urlSession: urlSession)
        }
    }
}
