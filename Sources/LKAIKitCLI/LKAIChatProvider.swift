//
//  LKAIChatProvider.swift
//  LKAIKitCLI
//
//  Created by Leo Ho on 2026/11/23.
//

import Foundation
import LKAIKit

/// `--provider` 可以選的 AI 服務，負責「供應商 → 讀取金鑰的環境變數、client 與金鑰檢查」的對應
///
/// - Note: 新增供應商時先加 case，編譯器會在 `apiKeyEnvironmentName`、`missingCredentialError`、
///   `makeClient` 與 `validateCredential` 的窮舉 `switch` 提醒要補上對應
/// - Note: 測試、spec、String Catalog 與 `run-tests.sh` 等其他地方視情況要改（例如值不是 API 金鑰、
///   憑證有到期時間、環境變數名稱不符合 `LKAI_<名稱>_API_KEY` 時），清單以 `docs/adding-a-provider.md` 第 3 章為準
/// - Note: 不依賴 ArgumentParser，與命令列解析的對接只寫在 `LKAICommand.swift`
enum LKAIChatProvider: String, CaseIterable, Sendable {

    /// Anthropic；`--provider` 的值是 `anthropic`
    case anthropic

    /// OpenAI；`--provider` 的值是 `openai`
    case openai

    /// Google Gemini；`--provider` 的值是 `google`
    case google

    /// Codex，金鑰是 ChatGPT 登入的 access token；`--provider` 的值是 `codex`
    case codex

    // MARK: - Properties

    /// Codex access token 的到期檢查預留的秒數：到期時間不晚於現在加上這段時間，就視為已經到期
    ///
    /// - Note: 5 分鐘涵蓋請求送達服務的時間與執行環境的時鐘誤差；access token 的效期約 10 天，
    ///   最後 5 分鐘不能用沒有實際損失
    /// - Note: 這是 `static`，因為有 case 的 `enum` 不能宣告 instance stored property
    private static let codexExpirationMargin: TimeInterval = 300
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

        case .codex:
            "LKAI_CODEX_ACCESS_TOKEN"
        }
    }

    /// 沒有給 `--apiKey`，所選供應商的環境變數也沒有值時，要丟出的輸入錯誤
    ///
    /// - Note: Anthropic、OpenAI 與 Google 是 `LKAIChatInputError.missingAPIKey(environmentName:)`，
    ///   帶這個供應商的環境變數名稱
    /// - Note: Codex 的值是 ChatGPT 登入的 access token，不是 API 金鑰，所以有自己的
    ///   `LKAIChatInputError.missingCodexAccessToken`，訊息寫出要放的是 `tokens.access_token`
    /// - Note: 每個 case 都寫出來、不寫 `default`，新增供應商時編譯器會提醒要決定缺少憑證時的訊息
    var missingCredentialError: LKAIChatInputError {
        switch self {
        case .anthropic, .openai, .google:
            .missingAPIKey(environmentName: apiKeyEnvironmentName)

        case .codex:
            .missingCodexAccessToken
        }
    }
}

// MARK: - Internal Method

extension LKAIChatProvider {

    /// 以預設設定建立這個供應商的 client
    ///
    /// - Parameters:
    ///   - apiKey: API 金鑰的原始值
    ///   - urlSession: 實際送出請求的 `URLSession`，逾時與連線設定由呼叫端決定
    /// - Returns: 對應供應商的 client；除了金鑰與 `URLSession`，其他設定都用預設值：
    ///   Anthropic 不開拒答備援，OpenAI、Gemini 與 Codex 不保存回應
    func makeClient(apiKey: String, urlSession: URLSession) -> any LKAIChatClientProtocol {
        switch self {
        case .anthropic:
            LKAnthropicClient(apiKey: apiKey, urlSession: urlSession)

        case .openai:
            LKOpenAIClient(apiKey: apiKey, urlSession: urlSession)

        case .google:
            LKGeminiClient(apiKey: apiKey, urlSession: urlSession)

        case .codex:
            LKOpenAICodexClient(accessToken: apiKey, urlSession: urlSession)
        }
    }

    /// 檢查金鑰現在還能不能用，不能用就丟出錯誤；只看金鑰本身，不連網
    ///
    /// - Parameters:
    ///   - credential: 要檢查的金鑰；Codex 的是 ChatGPT 登入的 access token
    ///   - now: 判斷有沒有到期的目前時間，由呼叫端傳入
    /// - Throws: 供應商是 Codex，金鑰讀得到到期時間，而且不晚於 `now` 加 5 分鐘（剛好相等也算）時，
    ///   也就是已經到期或 5 分鐘內到期，丟出 `LKAIChatInputError.expiredCodexAccessToken(expiration:)`
    /// - Note: Anthropic、OpenAI 與 Google 的金鑰沒有到期時間可讀，一律直接返回
    /// - Note: Codex 的 access token 讀不到到期時間（不是 JWT，或沒有 `exp`）時也直接返回，
    ///   能不能用交給伺服器判斷
    /// - Note: 預留 5 分鐘（`codexExpirationMargin`），讓請求送達服務之前到期的 token 也在送出前被拒絕
    /// - Note: 每個 case 都寫出來、不寫 `default`，新增供應商時編譯器會提醒要決定怎麼檢查
    /// - Note: 新增憑證有到期時間的供應商前，先讀 `docs/adding-a-provider.md` 第 3 章「憑證有到期時間的供應商」那一條，
    ///   以及第 7 章 `LKAIChatProvider` 與 `LKAIChatInputError` 互相引用的那一列
    func validateCredential(_ credential: LKAIAPIKey, now: Date) throws(LKAIChatInputError) {
        switch self {
        case .anthropic, .openai, .google:
            return

        case .codex:
            guard let expiration = LKOpenAICodexAccessToken(credential).expiration,
                  expiration <= now.addingTimeInterval(Self.codexExpirationMargin) else {
                return
            }
            throw .expiredCodexAccessToken(expiration: expiration)
        }
    }
}
