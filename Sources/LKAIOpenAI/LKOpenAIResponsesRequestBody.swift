//
//  LKOpenAIResponsesRequestBody.swift
//  LKAIOpenAI
//
//  Created by Leo Ho on 2026/11/22.
//

import Foundation
import LKAICore

/// 送給 OpenAI Responses API 的請求內容，編碼成 JSON 後放進 HTTP 請求
///
/// - Note: 不放 `temperature`、`top_p`，`reasoning` 只放 `effort`，其餘推理與取樣設定採用 API 預設值
/// - Note: App 沒有指定 effort 時不放 `reasoning`，請求內容和沒有這個欄位之前完全相同
/// - Note: `gpt-6-luna` 這類推理模型的 effort 不是 `none` 時，文件要求不要送 `temperature` 與 `top_p`
/// - Note: `LKOpenAIClient` 與 `LKOpenAICodexClient` 共用，修改前見 `docs/adding-a-provider.md` 第 3 章
///   「沿用那一家的實作」那一條的反向義務
struct LKOpenAIResponsesRequestBody: Encodable {

    // MARK: - Properties

    /// 要使用的模型識別碼
    let model: String

    /// 系統指示；沒有時為 nil，此時內容裡不出現 `instructions` 這個鍵
    let instructions: String?

    /// 依序排列的對話訊息
    let input: [Message]

    /// 最多輸出的 token 數，編碼成 `max_output_tokens`，照 App 傳入的值送出
    let maxOutputTokens: Int

    /// 是否以串流回應，一律為 `true`，非串流呼叫也一樣，再由呼叫端彙整
    let stream = true

    /// 是否讓 OpenAI 保存這次的回應，由呼叫的 client 決定
    let store: Bool

    /// 推理設定，只放 `effort`；App 沒有指定 effort 時為 nil，此時內容裡不出現 `reasoning` 這個鍵
    let reasoning: Reasoning?

    // MARK: - Init

    /// 依對話請求與保存設定建立請求內容
    ///
    /// - Parameters:
    ///   - request: App 傳入的對話請求
    ///   - shouldStoreResponses: 是否讓 OpenAI 保存回應，由呼叫的 client 決定
    init(request: LKAIChatRequest, shouldStoreResponses: Bool) {
        model = request.model
        instructions = request.systemPrompt
        input = request.messages.map { Message($0) }
        maxOutputTokens = request.maxOutputTokens
        store = shouldStoreResponses
        reasoning = request.effort.map { Reasoning($0) }
    }
}

// MARK: - Nested Types

extension LKOpenAIResponsesRequestBody {

    /// JSON 的鍵名；只有 `maxOutputTokens` 與 API 的 `max_output_tokens` 不同
    enum CodingKeys: String, CodingKey {

        /// 模型識別碼
        case model

        /// 系統指示
        case instructions

        /// 對話訊息
        case input

        /// 最多輸出的 token 數
        case maxOutputTokens = "max_output_tokens"

        /// 是否以串流回應
        case stream

        /// 是否保存回應
        case store

        /// 推理設定
        case reasoning
    }

    /// 一則對話訊息，角色與文字內容
    struct Message: Encodable {

        /// API 要求的角色名稱，`user` 或 `assistant`
        let role: String

        /// 訊息的文字內容
        let content: String

        /// 由函式庫的訊息轉成 API 的格式，角色轉成 API 的角色名稱
        ///
        /// - Parameter message: App 傳入的對話訊息
        init(_ message: LKAIMessage) {
            role = switch message.role {
            case .user:
                "user"

            case .assistant:
                "assistant"
            }
            content = message.text
        }
    }

    /// 推理設定，目前只放 `effort`，不送 `summary`、`context`、`mode`
    struct Reasoning: Encodable {

        /// API 要求的 effort 名稱，`noReasoning` 是 `none`，其餘和 case 同名
        let effort: String

        /// 由函式庫的 effort 等級轉成 API 的名稱，以窮舉的 `switch` 對應
        ///
        /// - Parameter effort: App 傳入的 effort 等級
        /// - Note: 不用 `rawValue`，也不寫 `default` 或 `@unknown default`：
        ///   同一個 package 內，`@nonexhaustive` 的 enum 視為可窮舉，
        ///   `LKAIEffort` 新增 case 時這裡會編譯失敗，提醒補上對應
        init(_ effort: LKAIEffort) {
            self.effort = switch effort {
            case .noReasoning:
                "none"

            case .minimal:
                "minimal"

            case .low:
                "low"

            case .medium:
                "medium"

            case .high:
                "high"

            case .xhigh:
                "xhigh"

            case .max:
                "max"
            }
        }
    }
}

// MARK: - Internal Method

extension LKOpenAIResponsesRequestBody {

    /// 編碼對話請求與保存設定，產生 Responses API 的 JSON 內容
    ///
    /// - Parameters:
    ///   - request: 要送出的對話請求
    ///   - shouldStoreResponses: 是否讓 OpenAI 保存回應
    /// - Returns: 編碼後的 JSON 內容
    /// - Throws: 編碼失敗時丟出 `invalidRequest`
    static func encodedData(
        for request: LKAIChatRequest,
        shouldStoreResponses: Bool
    ) throws(LKAIError) -> Data {
        let body = LKOpenAIResponsesRequestBody(
            request: request,
            shouldStoreResponses: shouldStoreResponses
        )
        do {
            return try JSONEncoder().encode(body)
        } catch {
            throw .invalidRequest(message: "The request body could not be encoded")
        }
    }
}
