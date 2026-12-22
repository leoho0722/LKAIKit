package io.github.leoho0722.lkaikit

/**
 * 一次對話結束時的資訊：為什麼結束、用了多少 token、實際回答的是哪個模型。
 *
 * 依值判斷相等，[toString] 列出全部欄位。之後新增欄位時加在建構子最後並給預設值。
 *
 * @property finishReason 生成結束的原因。
 * @property usage token 用量；服務沒有回報時為 `null`。
 * @property respondingModel 服務回報的、實際產生回答的模型識別碼；沒有回報時為 `null`。
 */
public class LKAIChatCompletion(
    public val finishReason: LKAIFinishReason,
    public val usage: LKAIUsage?,
    public val respondingModel: String?,
) {

    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is LKAIChatCompletion) return false
        return finishReason == other.finishReason &&
            usage == other.usage &&
            respondingModel == other.respondingModel
    }

    override fun hashCode(): Int {
        var result = finishReason.hashCode()
        result = 31 * result + (usage?.hashCode() ?: 0)
        result = 31 * result + (respondingModel?.hashCode() ?: 0)
        return result
    }

    override fun toString(): String =
        "LKAIChatCompletion(finishReason=$finishReason, usage=$usage, respondingModel=$respondingModel)"
}
