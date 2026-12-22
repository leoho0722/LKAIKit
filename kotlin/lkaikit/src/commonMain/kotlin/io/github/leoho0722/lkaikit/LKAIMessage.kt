package io.github.leoho0722.lkaikit

/**
 * 一則對話訊息，內容只有文字。
 *
 * [toString] 只列出角色與文字長度，不含文字本身。依值判斷相等。之後新增欄位時加在建構子最後並給預設值。
 *
 * @property role 這則訊息的角色，使用者或助理。
 * @property text 訊息的文字內容。
 */
public class LKAIMessage(
    public val role: LKAIMessageRole,
    public val text: String,
) {

    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is LKAIMessage) return false
        return role == other.role && text == other.text
    }

    override fun hashCode(): Int = 31 * role.hashCode() + text.hashCode()

    /** 列出角色與文字長度（`String.length`），不含文字本身。 */
    override fun toString(): String = "LKAIMessage(role=$role, textLength=${text.length})"
}
