//
//  LKAIEffort.swift
//  LKAICore
//
//  Created by Leo Ho on 2026/12/5.
//

/// 請模型投入多少思考與推理的等級，由低到高排列，raw value 是等級的名稱
///
/// - Note: 支援哪些等級依供應商與模型而定；client 照原樣送出 App 選的等級，
///   服務不接受時以 `LKAIError.invalidRequest` 回報，訊息是服務的原文，通常會列出可用的值
/// - Note: 2026-12-05 查證時各家可用的值：Anthropic 的 `claude-haiku-5-5` 是 `low` 到 `max`；
///   OpenAI 與 Codex 的 `gpt-6-luna` 是 `minimal` 以外的六個；Gemini 是 `minimal` 到 `xhigh`，
///   `gemini-3.5-flash-lite` 不支援 `xhigh`
/// - Note: 之後可能新增 case，App 對它做 `switch` 時必須寫 `@unknown default`
@nonexhaustive
public enum LKAIEffort: String, CaseIterable, Sendable {

    /// 不推理，raw value 是 `none`
    ///
    /// - Note: 不叫 `none`：`LKAIChatRequest.effort` 是 `LKAIEffort?`，寫 `.none` 時 Swift 會解成
    ///   `Optional.none`，也就是不送 effort、改用模型的預設值，App 想關掉推理卻不會出錯
    case noReasoning = "none"

    /// 最少的推理
    case minimal

    /// 低
    case low

    /// 中
    case medium

    /// 高
    case high

    /// 比 `high` 更高
    case xhigh

    /// 最高
    case max
}
