//
//  LKAIAPIKey.swift
//  LKAICore
//
//  Created by Leo Ho on 2026/11/22.
//

import Foundation

/// 保管 API 金鑰的包裝型別，印出、記錄或 `dump(_:)` 時一律只顯示 `LKAIAPIKey(redacted)`
///
/// - Note: 只有三種用途可以在這個型別以外讀 `unredactedValue`：組 HTTP 請求、把金鑰交給 client、
///   讀出憑證內含、本身不是密鑰的資訊（例如 JWT 的 claims），
///   不保留原始值，也不保留它的片段；其他地方不要碰原始值
/// - Note: 要遮蔽文字中的金鑰時呼叫 `redactingKey(in:)`，不必讀原始值
/// - Note: `description`、`debugDescription` 都是 `LKAIAPIKey(redacted)`，`customMirror` 沒有子項目
/// - Note: 多一層保護：之後有人在 client 的描述加上金鑰欄位，或忘了寫某個遵循，金鑰仍然只會顯示成遮蔽文字
package struct LKAIAPIKey: Sendable {

    // MARK: - Properties

    /// 建立時的原始金鑰，只給三種用途讀取：組 HTTP 請求（例如放進請求標頭）、把金鑰交給 client，
    /// 以及讀出憑證內含、本身不是密鑰的資訊（例如 JWT 的 claims），不保留原始值，也不保留它的片段
    package let unredactedValue: String

    // MARK: - Init

    /// 以原始金鑰建立
    ///
    /// - Parameter unredactedValue: App 保管的原始金鑰
    package init(_ unredactedValue: String) {
        self.unredactedValue = unredactedValue
    }
}

// MARK: - Internal Method

extension LKAIAPIKey {

    /// 把文字中出現的金鑰都換成 `[REDACTED]`
    ///
    /// - Parameter text: 可能含有金鑰的文字，例如供應商回報的錯誤訊息
    /// - Returns: 每一處金鑰都換掉的文字；沒有金鑰，或金鑰是空字串、只有空白時，內容不變
    /// - Note: 比對時去掉金鑰前後的空白與換行：HTTP 標頭的值不含它們，服務回報的是去掉之後的金鑰
    /// - Note: 空字串不能當成要換掉的文字，只有空白的金鑰會換掉一般文字的空白，所以先排除
    /// - Note: 以 `.literal` 逐字比對；以 `Character` 比對時，金鑰後面緊接著組合用字元就會找不到
    package func redactingKey(in text: String) -> String {
        let key = unredactedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            return text
        }
        return text.replacingOccurrences(
            of: key,
            with: "[REDACTED]",
            options: .literal
        )
    }
}

// MARK: - CustomDebugStringConvertible

extension LKAIAPIKey: CustomDebugStringConvertible {

    /// 除錯用的描述，內容與 `description` 相同，固定是 `LKAIAPIKey(redacted)`
    package var debugDescription: String {
        description
    }
}

// MARK: - CustomReflectable

extension LKAIAPIKey: CustomReflectable {

    /// `dump(_:)` 與 Mirror 看到的內容，沒有任何子項目，原始值不會被印出來
    package var customMirror: Mirror {
        Mirror(self, children: [], displayStyle: .struct)
    }
}

// MARK: - CustomStringConvertible

extension LKAIAPIKey: CustomStringConvertible {

    /// 描述固定是 `LKAIAPIKey(redacted)`，刻意不含原始值，免得金鑰被寫進 log
    package var description: String {
        "LKAIAPIKey(redacted)"
    }
}
