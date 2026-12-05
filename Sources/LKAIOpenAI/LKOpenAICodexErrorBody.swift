//
//  LKOpenAICodexErrorBody.swift
//  LKAIOpenAI
//
//  Created by Leo Ho on 2026/12/5.
//

import LKAICore

/// Codex 端點在 OpenAI 格式之外的錯誤內容，只有一個字串 `detail`
///
/// - Note: 例如 `{"detail":"Store must be set to false"}`，4xx 與 5xx 的回應都可能是這個格式
/// - Note: OpenAI 格式的外層是 `error` 物件，由 `LKOpenAIErrorBody` 解碼，這裡不處理
/// - Note: 同時帶 `detail` 與 `error` 的回應，兩種格式都解得出來，由 client 先套用 OpenAI 的規則
struct LKOpenAICodexErrorBody: Decodable {

    // MARK: - Properties

    /// 服務回報的錯誤說明，例如 `Store must be set to false`
    let detail: String

    // MARK: - Init

    /// 解碼 HTTP 錯誤回應的內容；不是 JSON 物件，或 `detail` 不存在、不是字串時為 nil，呼叫端改用預設分類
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
