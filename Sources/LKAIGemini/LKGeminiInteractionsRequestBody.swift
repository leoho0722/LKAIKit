//
//  LKGeminiInteractionsRequestBody.swift
//  LKAIGemini
//
//  Created by Leo Ho on 2026/11/22.
//

import LKAICore

/// 送給 Gemini Interactions API 的請求內容，編碼成 JSON 後放進 HTTP 請求
///
/// - Note: 不送 `temperature`、`top_p`、`top_k`，取樣一律採用 API 預設值
/// - Note: 有 `effort` 時送 `thinking_level`，沒有時思考也採用 API 預設值
/// - Note: 不送 `thinking_budget` 的原因：Gemini 3.x 的文件不再建議使用，與 `thinking_level` 同時送出時會回 400
/// - Note: Gemini 4 與 3.6 以上的模型，文件寫明會忽略取樣參數
/// - Note: 以沒有 snake_case 策略的 `JSONEncoder` 編碼，所以多字的鍵都要在 `CodingKeys` 寫出原始值
struct LKGeminiInteractionsRequestBody: Encodable {

    // MARK: - Properties

    /// 要使用的模型識別碼
    let model: String

    /// 系統指示；沒有時為 nil，此時內容裡不出現 `system_instruction` 這個鍵
    let systemInstruction: String?

    /// 依序排列的對話步驟，每則訊息一個步驟
    let input: [Step]

    /// 生成設定，放最多輸出的 token 數，有 `effort` 時再加上思考等級
    let generationConfig: GenerationConfig

    /// 是否以串流回應，一律為 `true`，非串流呼叫也一樣，再由呼叫端彙整
    let stream = true

    /// 是否讓 Gemini 保存這次的回應，由 App 建立 client 時決定
    let store: Bool

    // MARK: - Init

    /// 依對話請求與保存設定建立請求內容
    ///
    /// - Parameters:
    ///   - request: App 傳入的對話請求
    ///   - shouldStoreResponses: 建立 client 時選擇的回應保存設定
    init(request: LKAIChatRequest, shouldStoreResponses: Bool) {
        model = request.model
        systemInstruction = request.systemPrompt
        input = request.messages.map { Step($0) }
        generationConfig = GenerationConfig(
            maxOutputTokens: request.maxOutputTokens,
            effort: request.effort
        )
        store = shouldStoreResponses
    }
}

// MARK: - Nested Types

extension LKGeminiInteractionsRequestBody {

    /// JSON 的鍵名；`systemInstruction` 與 `generationConfig` 與 API 的 snake_case 鍵不同
    enum CodingKeys: String, CodingKey {

        /// 模型識別碼
        case model

        /// 系統指示
        case systemInstruction = "system_instruction"

        /// 對話步驟
        case input

        /// 生成設定
        case generationConfig = "generation_config"

        /// 是否以串流回應
        case stream

        /// 是否保存回應
        case store
    }

    /// 一個對話步驟，對應一則訊息：步驟類型與內容
    struct Step: Encodable {

        /// API 要求的步驟類型，使用者的訊息是 `user_input`，助理的訊息是 `model_output`
        let type: String

        /// 步驟的內容，只有一段文字
        let content: [Content]

        /// 由函式庫的訊息轉成 API 的格式，角色轉成 API 的步驟類型
        ///
        /// - Parameter message: App 傳入的對話訊息
        init(_ message: LKAIMessage) {
            type = switch message.role {
            case .user:
                "user_input"

            case .assistant:
                "model_output"
            }
            content = [Content(text: message.text)]
        }
    }

    /// 步驟內容的一段文字
    struct Content: Encodable {

        /// 內容類型，一律為 `text`
        let type = "text"

        /// 文字內容
        let text: String
    }

    /// 生成設定，放最多輸出的 token 數；有 `effort` 時再加上思考等級
    struct GenerationConfig: Encodable {

        /// 最多輸出的 token 數，編碼成 `max_output_tokens`，照 App 傳入的值送出
        let maxOutputTokens: Int

        /// 思考等級，編碼成 `thinking_level`；App 沒有指定 `effort` 時為 nil，此時內容裡不出現這個鍵
        let thinkingLevel: String?

        /// 依 App 傳入的輸出上限與 `effort` 建立生成設定
        ///
        /// - Parameters:
        ///   - maxOutputTokens: 最多輸出的 token 數
        ///   - effort: App 指定的思考等級；沒有指定時為 nil，不送 `thinking_level`
        /// - Note: 不用 `rawValue`，也不寫 `default` 或 `@unknown default`：
        ///   同一個 package 內，`@nonexhaustive` 的 enum 視為可窮舉，
        ///   `LKAIEffort` 新增 case 時這裡會編譯失敗，提醒補上對應
        init(maxOutputTokens: Int, effort: LKAIEffort?) {
            self.maxOutputTokens = maxOutputTokens
            thinkingLevel = switch effort {
            case nil:
                nil

            case .noReasoning?:
                "none"

            case .minimal?:
                "minimal"

            case .low?:
                "low"

            case .medium?:
                "medium"

            case .high?:
                "high"

            case .xhigh?:
                "xhigh"

            case .max?:
                "max"
            }
        }

        /// JSON 的鍵名；`maxOutputTokens` 與 `thinkingLevel` 都與 API 的 snake_case 鍵不同
        enum CodingKeys: String, CodingKey {

            /// 最多輸出的 token 數
            case maxOutputTokens = "max_output_tokens"

            /// 思考等級
            case thinkingLevel = "thinking_level"
        }
    }
}
