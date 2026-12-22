package io.github.leoho0722.lkaikit

/**
 * 串流對話過程中依序交出的事件：先是一段一段的文字 [TextDelta]，最後是一次結束事件 [Finished]。
 *
 * 建構子是 `internal`，函式庫以外不能新增事件。之後可能新增事件，App 用 `when` 判斷時必須寫 `else`。
 * 兩個子類別的建構子是公開的，App 的測試替身可以自己組出事件。
 */
public abstract class LKAIChatStreamEvent internal constructor() {

    /**
     * 模型新產生的一段文字，要由呼叫端自己串接。
     *
     * [toString] 只列出文字長度，不含文字本身。依值判斷相等。
     *
     * @property text 這一段新增的文字。
     */
    public class TextDelta(
        public val text: String,
    ) : LKAIChatStreamEvent() {

        override fun equals(other: Any?): Boolean {
            if (this === other) return true
            if (other !is TextDelta) return false
            return text == other.text
        }

        override fun hashCode(): Int = text.hashCode()

        /** 列出文字長度（`String.length`），不含文字本身。 */
        override fun toString(): String = "TextDelta(textLength=${text.length})"
    }

    /**
     * 串流的最後一個事件，在串流最後出現一次，帶著結束時的資訊。依值判斷相等。
     *
     * @property completion 結束原因、token 用量與實際回答的模型。
     */
    public class Finished(
        public val completion: LKAIChatCompletion,
    ) : LKAIChatStreamEvent() {

        override fun equals(other: Any?): Boolean {
            if (this === other) return true
            if (other !is Finished) return false
            return completion == other.completion
        }

        override fun hashCode(): Int = completion.hashCode()

        override fun toString(): String = "Finished(completion=$completion)"
    }
}
