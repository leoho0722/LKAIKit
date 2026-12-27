//
//  LKOpenAICodexErrorBody.swift
//  LKAIOpenAI
//
//  Created by Leo Ho on 2026/12/5.
//

import LKAICore

/// Codex 端點在 OpenAI 格式之外的錯誤內容，只有一個 `detail`，是字串、驗證錯誤的清單或帶代碼的物件
///
/// - Note: 字串的例子是 `{"detail":"Store must be set to false"}`，4xx 與 5xx 的回應都可能是這個格式
/// - Note: 清單是 FastAPI 驗證錯誤的格式，例如
///   `{"detail":[{"type":"missing","loc":["body","input"],"msg":"Field required","input":null}]}`，
///   4xx 與 5xx 的回應都可能是；只依格式推論，沒有實際觸發過
/// - Note: 清單的每一項寫成 `loc` 的元素以 `.` 串接、接 `: ` 與 `msg`，
///   例如 `body.input: Field required`；`loc` 沒有或是空清單時只有 `msg`；各項以 `; ` 串接
/// - Note: 清單項目的 `type`、`input` 與 `ctx` 不解碼、不放進文字：`input` 可能回顯請求內容
/// - Note: 物件的例子是 `{"detail":{"code":"invalid_workspace_selected"}}`，
///   來源是 openai/codex 的 issue 24495，沒有實際觸發過；只取 `code`，其他欄位沒有查到格式，不放進錯誤，因為可能回顯請求內容
/// - Note: 清單是空的、某一項沒有字串 `msg`、物件沒有字串 `code` 或 `code` 只含空白，
///   或 `detail` 是其他型別時，視為解碼失敗
/// - Note: OpenAI 格式的外層是 `error` 物件，由 `LKOpenAIErrorBody` 解碼，這裡不處理
/// - Note: 同時帶 `detail` 與 `error` 的回應，兩種格式都解得出來，由 client 先套用 OpenAI 的規則
struct LKOpenAICodexErrorBody {

    // MARK: - Properties

    /// 服務回報的錯誤說明或代碼
    let detail: Detail

    // MARK: - Init

    /// 解碼 HTTP 錯誤回應的內容；不是 JSON 物件，或 `detail` 的形狀不符時為 nil，呼叫端改用預設分類
    ///
    /// - Parameter text: 錯誤回應的內容，一段 JSON 文字
    init?(text: String) {
        let decoded = try? LKAISnakeCaseJSON.decode(Self.self, from: text) // 失敗可忽略，因為會改用預設分類
        guard let body = decoded else {
            return nil
        }
        self = body
    }
}

// MARK: - Nested Types

extension LKOpenAICodexErrorBody {

    /// `detail` 的內容，說明文字與代碼適用的狀態碼不同，由 client 決定怎麼分類
    enum Detail {

        /// 說明文字，例如 `Store must be set to false`；驗證錯誤的清單已串接成一段文字
        ///
        /// - Parameter string: 說明文字；是字串時照服務的原樣
        case text(String)

        /// 物件形式的代碼，例如 `invalid_workspace_selected`
        ///
        /// - Parameter string: 服務的代碼，即 `detail.code`，不會只含空白
        case code(String)
    }

    /// 最外層用到的鍵
    private enum CodingKeys: String, CodingKey {

        /// 錯誤說明，字串、驗證錯誤的清單或帶代碼的物件
        case detail
    }

    /// 物件形式的 `detail`，只用到代碼
    private struct CodedDetail: Decodable {

        /// 錯誤代碼，例如 `invalid_workspace_selected`；沒有或不是字串時解碼失敗
        let code: String
    }

    /// 驗證錯誤清單的一項，只用到出錯的位置與說明
    private struct ValidationItem: Decodable {

        /// 出錯的位置，例如 `["body","input",0,"content"]`；沒有或為 null 時為 nil
        let loc: [LocationElement]?

        /// 出錯的說明，例如 `Field required`；沒有或不是字串時，整個項目解碼失敗
        let msg: String

        /// 項目寫成一段文字：位置以 `.` 串接、接 `: `、再接說明；沒有位置或位置是空清單時只有說明
        var text: String {
            guard let loc, !loc.isEmpty else {
                return msg
            }
            let path = loc.map(\.text).joined(separator: ".")
            return "\(path): \(msg)"
        }
    }

    /// 出錯位置的一個元素，是欄位名稱的字串，或陣列索引的整數
    private struct LocationElement: Decodable {

        /// 元素的文字；整數寫成十進位文字
        let text: String

        /// 解出一個字串或整數元素
        ///
        /// - Parameter decoder: 提供元素內容的解碼器
        /// - Throws: 元素既不是字串也不是整數時丟出 `DecodingError`
        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let name = try? container.decode(String.self) { // 失敗可忽略，因為不是字串就改當作整數解碼
                text = name
            } else {
                text = try String(container.decode(Int.self))
            }
        }
    }
}

// MARK: - Decodable

extension LKOpenAICodexErrorBody: Decodable {

    /// 解出 `detail`：字串照原樣，物件取代碼，驗證錯誤的清單串接成一段文字
    ///
    /// - Parameter decoder: 提供 JSON 內容的解碼器
    /// - Throws: `detail` 不存在、清單是空的、某一項沒有字串 `msg`、物件沒有字串 `code` 或 `code` 只含空白，
    ///   或 `detail` 是其他型別時丟出 `DecodingError`
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let text = try? container.decode(String.self, forKey: .detail) { // 失敗可忽略，因為不是字串就改當作物件解碼
            detail = .text(text)
            return
        }
        // 失敗可忽略，因為不是物件就改當作清單解碼
        if let coded = try? container.decode(CodedDetail.self, forKey: .detail) {
            guard coded.code.contains(where: { !$0.isWhitespace }) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .detail,
                    in: container,
                    debugDescription: "The detail code is blank"
                )
            }
            detail = .code(coded.code)
            return
        }
        let items = try container.decode([ValidationItem].self, forKey: .detail)
        guard !items.isEmpty else {
            throw DecodingError.dataCorruptedError(
                forKey: .detail,
                in: container,
                debugDescription: "The detail list is empty"
            )
        }
        detail = .text(items.map(\.text).joined(separator: "; "))
    }
}
