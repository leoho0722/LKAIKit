package io.github.leoho0722.lkaikit

/**
 * 一次對話消耗的 token 用量，各供應商統一成同一種算法，只供觀察與粗估，不保證能精確計費。
 *
 * 依值判斷相等，[toString] 列出全部欄位。之後新增欄位時加在建構子最後並給預設值。
 *
 * @property inputTokens 送進模型的 token 數，包含讀自快取的部分。
 * @property outputTokens 模型產生的 token 數，包含思考或推理的部分。
 * @property cachedInputTokens 輸入 token 中讀自快取的部分；服務沒有提供時為 `null`，不是 0。
 * @property reasoningOutputTokens 輸出 token 中用在思考或推理的部分；服務沒有提供時為 `null`，不是 0。
 */
public class LKAIUsage(
    public val inputTokens: Int,
    public val outputTokens: Int,
    public val cachedInputTokens: Int?,
    public val reasoningOutputTokens: Int?,
) {

    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is LKAIUsage) return false
        return inputTokens == other.inputTokens &&
            outputTokens == other.outputTokens &&
            cachedInputTokens == other.cachedInputTokens &&
            reasoningOutputTokens == other.reasoningOutputTokens
    }

    override fun hashCode(): Int {
        var result = inputTokens
        result = 31 * result + outputTokens
        result = 31 * result + (cachedInputTokens ?: 0)
        result = 31 * result + (reasoningOutputTokens ?: 0)
        return result
    }

    override fun toString(): String =
        "LKAIUsage(inputTokens=$inputTokens, outputTokens=$outputTokens, " +
            "cachedInputTokens=$cachedInputTokens, reasoningOutputTokens=$reasoningOutputTokens)"
}
