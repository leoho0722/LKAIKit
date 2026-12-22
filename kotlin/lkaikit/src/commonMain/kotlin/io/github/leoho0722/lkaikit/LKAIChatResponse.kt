package io.github.leoho0722.lkaikit

/**
 * 非串流對話的結果：完整的回答文字，加上結束時的資訊。
 *
 * [toString] 只列出文字長度與結束時的資訊，不含回答的文字。依值判斷相等。之後新增欄位時加在建構子最後並給預設值。
 *
 * @property text 完整的回答文字，由所有 [LKAIChatStreamEvent.TextDelta] 的文字依序串接而成。
 * @property completion 結束時的資訊，例如 `response.completion.finishReason`。
 */
public class LKAIChatResponse(
    public val text: String,
    public val completion: LKAIChatCompletion,
) {

    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is LKAIChatResponse) return false
        return text == other.text && completion == other.completion
    }

    override fun hashCode(): Int = 31 * text.hashCode() + completion.hashCode()

    /** 列出文字長度（`String.length`）與結束時的資訊，不含回答的文字。 */
    override fun toString(): String = "LKAIChatResponse(textLength=${text.length}, completion=$completion)"
}
