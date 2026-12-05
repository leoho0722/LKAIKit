//
//  LKOpenAICodexAccessToken.swift
//  LKAIOpenAI
//
//  Created by Leo Ho on 2026/12/5.
//

import Foundation
import LKAICore

/// 從 ChatGPT 登入取得的 access token 讀出到期時間與帳號 ID，只保存這兩個值，不保存 token
///
/// - Note: 不驗證簽章，只讀 payload，也就是 token 以 `.` 分成三段的第二段，
///   以 base64url 解碼成 JSON 物件
/// - Note: token 不是三段、payload 無法解碼，或欄位不存在、型別不對時，對應的值是 nil，
///   不丟出錯誤；兩個值各自獨立，一個讀不到不影響另一個
/// - Note: 解碼經 `LKAISnakeCaseJSON`，它把 JSON 的鍵轉成 camelCase 再比對，所以手寫的鍵一般不寫 raw value；
///   `https://api.openai.com/auth` 是例外：它不能寫成 Swift 的 case 名稱，case 名稱只能和鍵不同，
///   所以寫 raw value；這個鍵沒有底線，轉換不會改它，raw value 才比對得到
/// - Note: 內層的 `chatgpt_account_id` 轉換後是 `chatgptAccountId`，屬性直接用這個名稱，不寫 raw value
/// - Note: token 與帳號 ID 都不會出現在 `description`、`debugDescription` 與 `dump(_:)`
package struct LKOpenAICodexAccessToken: Sendable {

    // MARK: - Properties

    /// token 的到期時間；token 沒有 `exp`，或 `exp` 不是數字時為 nil
    package let expiration: Date?

    /// ChatGPT 帳號 ID；token 沒有帳號 ID，或讀不出來時為 nil；只有同一個 target 的 `LKOpenAICodexClient` 讀它，`lkai` 讀不到
    let accountID: String?

    // MARK: - Init

    /// 讀出 access token 的到期時間與帳號 ID，讀不到的值是 nil，不丟出錯誤
    ///
    /// - Parameter token: 從 ChatGPT 登入取得的 access token，只在這個 init 讀它的原始值，不保存
    package init(_ token: LKAIAPIKey) {
        let payload = Payload(token: token.unredactedValue)
        expiration = payload?.exp.map { Date(timeIntervalSince1970: $0) }
        accountID = payload?.auth?.chatgptAccountId
    }
}

// MARK: - Nested Types

extension LKOpenAICodexAccessToken {

    /// access token 的 payload，只解出到期時間與帳號 ID 用得到的欄位
    ///
    /// - Note: 兩個欄位各自解碼，一個欄位的型別不對時，只有那個欄位是 nil
    private struct Payload: Decodable {

        /// 到期時間，從 1970-01-01T00:00:00Z 起算的秒數；不存在或不是數字時為 nil
        let exp: Double?

        /// `https://api.openai.com/auth` 物件；不存在、不是物件或沒有帳號 ID 時為 nil
        let auth: Auth?

        /// 讀出 token 的 payload；不是三段、無法解碼或不是 JSON 物件時為 nil
        ///
        /// - Parameter token: access token 的原始文字
        init?(token: String) {
            let parts = token.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count == 3 else {
                return nil
            }
            let base64 = String(parts[1])
                .replacingOccurrences(of: "-", with: "+")
                .replacingOccurrences(of: "_", with: "/")
            let padding = String(repeating: "=", count: (4 - base64.count % 4) % 4)
            guard let data = Data(base64Encoded: base64 + padding),
                  let text = String(data: data, encoding: .utf8) else {
                return nil
            }
            let decoded = try? LKAISnakeCaseJSON.decode(Self.self, from: text) // 失敗可忽略，因為讀不到就當作沒有
            guard let payload = decoded else {
                return nil
            }
            self = payload
        }

        /// 解出 `exp` 與 `https://api.openai.com/auth`，各自失敗時只讓該欄位是 nil
        ///
        /// - Parameter decoder: 提供 payload JSON 內容的解碼器
        /// - Throws: payload 不是 JSON 物件時丟出 `DecodingError`
        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            exp = try? container.decodeIfPresent(Double.self, forKey: .exp) // 失敗可忽略，因為型別不對就當作沒有
            auth = try? container.decodeIfPresent(Auth.self, forKey: .auth) // 失敗可忽略，因為型別不對就當作沒有
        }

        /// payload 用到的鍵
        enum CodingKeys: String, CodingKey {

            /// 到期時間；能直接寫成 case 名稱，所以不寫 raw value
            case exp

            /// 帳號資料的物件；鍵不能寫成 case 名稱，所以寫 raw value；鍵沒有底線，snake_case 轉換不改它，raw value 才比對得到
            case auth = "https://api.openai.com/auth"
        }

        /// `https://api.openai.com/auth` 物件，只用到帳號 ID
        struct Auth: Decodable {

            /// 帳號 ID，即 `chatgpt_account_id`；沒有或不是字串時，整個物件解碼失敗
            let chatgptAccountId: String
        }
    }
}

// MARK: - CustomDebugStringConvertible

extension LKOpenAICodexAccessToken: CustomDebugStringConvertible {

    /// 除錯用的描述，內容與 `description` 相同，固定是 `LKOpenAICodexAccessToken(redacted)`
    package var debugDescription: String {
        description
    }
}

// MARK: - CustomReflectable

extension LKOpenAICodexAccessToken: CustomReflectable {

    /// `dump(_:)` 與 Mirror 看到的內容，沒有任何子項目，帳號 ID 不會被印出來
    package var customMirror: Mirror {
        Mirror(self, children: [], displayStyle: .struct)
    }
}

// MARK: - CustomStringConvertible

extension LKOpenAICodexAccessToken: CustomStringConvertible {

    /// 描述固定是 `LKOpenAICodexAccessToken(redacted)`，刻意不含帳號 ID，免得使用者的識別資料被寫進 log
    package var description: String {
        "LKOpenAICodexAccessToken(redacted)"
    }
}
