//
//  LKAIChatCredential.swift
//  LKAIKitCLI
//
//  Created by Leo Ho on 2027/1/2.
//

import LKAIKit

/// 這次對話使用的憑證與它的種類
///
/// - Note: 種類由憑證的來源（選項或哪一個環境變數）決定，不看內容的開頭文字：供應商改格式時，
///   依文字判斷會無聲放錯請求標頭
enum LKAIChatCredential: Sendable {

    /// API 金鑰
    ///
    /// - Parameter value: 金鑰；印出與記錄時只會顯示遮蔽文字
    case apiKey(LKAIAPIKey)

    /// 短效的 access token，只有 `accessTokenEnvironmentName` 有值的供應商會用到
    ///
    /// - Parameter value: access token；印出與記錄時只會顯示遮蔽文字
    case accessToken(LKAIAPIKey)
}

// MARK: - Computed Properties

extension LKAIChatCredential {

    /// 憑證的值，不分種類，用來遮蔽錯誤細節與建立 client
    var value: LKAIAPIKey {
        switch self {
        case .apiKey(let value), .accessToken(let value):
            value
        }
    }
}
