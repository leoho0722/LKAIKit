package io.github.leoho0722.lkaikit

/**
 * 對話訊息的角色，只有使用者與助理兩種。
 *
 * 系統指示不是角色，放在 [LKAIChatRequest.systemPrompt]。和 Swift 版一樣不預期新增角色：新增角色會改變請求的內容。
 */
public enum class LKAIMessageRole {

    /** 使用者發出的訊息。 */
    USER,

    /** 助理回覆的訊息。 */
    ASSISTANT,
}
