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
/// - Note: 要在換供應商時保留等級，選 `low`、`medium`、`high`：2026-12-05 查證時，Anthropic、
///   OpenAI、Gemini 與 Codex 都列為可用、也沒有實測被拒絕的只有這三個，四家都實際送過的只有 `low`
/// - Note: 其他等級都有供應商或模型不接受：`none` 被 Anthropic 與 Gemini 拒絕，`minimal` 被
///   Anthropic 與 `gpt-6-luna`（OpenAI 與 Codex）拒絕，`xhigh` 被 `gemini-3.5-flash-lite` 拒絕，
///   Gemini 的錯誤訊息列出的值不含 `max`
/// - Note: 各家、各模型的可用值見 `docs/adding-a-provider.md` 第 4 章的「effort」一列
/// - Note: 之後可能新增 case，App 對它做 `switch` 時必須寫 `@unknown default`
@nonexhaustive
public enum LKAIEffort: String, CaseIterable, Sendable {

    /// 不推理，七個等級中最低；送出的值與 `lkai --effort` 的值都是 `none`
    ///
    /// - Note: 不叫 `none`：`LKAIChatRequest.effort` 是 `LKAIEffort?`，寫 `.none` 時 Swift 會解成
    ///   `Optional.none`，也就是不送 effort、改用模型的預設值，App 想關掉推理卻不會出錯
    case noReasoning = "none"

    /// 最少的推理，高於不推理、低於 `low`；送出的值與 `lkai --effort` 的值都是 `minimal`
    case minimal

    /// 低度的推理，高於 `minimal`；送出的值與 `lkai --effort` 的值都是 `low`
    case low

    /// 中等的推理，介於 `low` 與 `high` 之間；送出的值與 `lkai --effort` 的值都是 `medium`
    case medium

    /// 高度的推理，介於 `medium` 與 `xhigh` 之間；送出的值與 `lkai --effort` 的值都是 `high`
    case high

    /// 比 `high` 更高的推理，只低於 `max`；送出的值與 `lkai --effort` 的值都是 `xhigh`
    case xhigh

    /// 七個等級中最高的推理；送出的值與 `lkai --effort` 的值都是 `max`
    case max
}
