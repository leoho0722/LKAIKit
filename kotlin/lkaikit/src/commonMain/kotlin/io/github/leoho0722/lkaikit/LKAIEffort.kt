package io.github.leoho0722.lkaikit

/**
 * 請模型投入多少思考與推理的等級，由低到高排列。
 *
 * 支援哪些等級依供應商與模型而定；client 照原樣送出 App 選的等級，服務不接受時以 [LKAIException.InvalidRequest] 回報，
 * 它的 `developerMessage` 是服務的原文，通常會列出可用的值。
 *
 * 要在換供應商時保留等級，選 [LOW]、[MEDIUM]、[HIGH]：2026-12-05 查證時，Anthropic、OpenAI 與 Gemini 都列為可用、
 * 也沒有實測被拒絕的只有這三個，其中三家都實測接受的只有 [LOW]。其他等級都有供應商或模型不接受：[NO_REASONING] 被
 * Anthropic 與 Gemini 拒絕，[MINIMAL] 被 Anthropic 與 OpenAI 的 `gpt-6-luna` 拒絕，[XHIGH] 被 `gemini-3.5-flash-lite` 拒絕，
 * Gemini 的錯誤訊息列出的值不含 [MAX]。
 *
 * 思考與推理用掉的 token 算在 [LKAIChatRequest.maxOutputTokens] 內，等級越高越可能先用完輸出上限。
 *
 * 之後可能新增值，App 用 `when` 判斷時請寫 `else`。
 */
public enum class LKAIEffort {

    /** 不推理，七個等級中最低。 */
    NO_REASONING,

    /** 最少的推理，高於 [NO_REASONING]、低於 [LOW]。 */
    MINIMAL,

    /** 低度的推理，高於 [MINIMAL]。 */
    LOW,

    /** 中等的推理，介於 [LOW] 與 [HIGH] 之間。 */
    MEDIUM,

    /** 高度的推理，介於 [MEDIUM] 與 [XHIGH] 之間。 */
    HIGH,

    /** 比 [HIGH] 更高的推理，只低於 [MAX]。 */
    XHIGH,

    /** 七個等級中最高的推理。 */
    MAX,
}
