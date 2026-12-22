package io.github.leoho0722.lkaikit

/**
 * 一次對話呼叫的請求內容：要用的模型、依序排列的訊息、可選的系統指示、最多輸出的 token 數與可選的 effort 等級。
 *
 * 建立時不檢查內容；client 在收集串流、送出網路請求前才檢查，不合法時丟出 [LKAIException.InvalidRequest]。
 * 依序檢查模型是否為空字串、是否沒有任何訊息、[maxOutputTokens] 是否小於 1，只回報第一個違反的規則；
 * 模型不修剪空白，所以只有空白的模型名稱會通過檢查。
 *
 * [toString] 只列出訊息與系統指示的文字長度，不含文字本身，App 把請求寫進 log 時不會帶出對話內容。
 * 依值判斷相等。之後新增欄位時加在建構子最後並給預設值。
 *
 * @param model 要使用的模型識別碼，格式依供應商而定，例如 `claude-haiku-5-5`。
 * @param messages 依序排列的對話訊息；建立時複製一份，之後修改傳入的 list 不影響這個請求。
 * @param systemPrompt 系統指示，沒有時為 `null`；它不是對話中的一則訊息。
 * @param maxOutputTokens 最多輸出的 token 數，呼叫端必須指定。
 * @param effort 請模型投入多少思考與推理；`null` 時不送任何 effort 設定，由服務套用模型的預設值。
 */
public class LKAIChatRequest(
    model: String,
    messages: List<LKAIMessage>,
    systemPrompt: String? = null,
    maxOutputTokens: Int,
    effort: LKAIEffort? = null,
) {

    /** 要使用的模型識別碼。 */
    public val model: String = model

    /** 依序排列的對話訊息，只包含使用者與助理的文字訊息。 */
    public val messages: List<LKAIMessage> = messages.toList()

    /** 系統指示，沒有時為 `null`。 */
    public val systemPrompt: String? = systemPrompt

    /** 最多輸出的 token 數；思考與推理用掉的 token 也算在內。 */
    public val maxOutputTokens: Int = maxOutputTokens

    /** effort 等級，沒有時為 `null`。 */
    public val effort: LKAIEffort? = effort

    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is LKAIChatRequest) return false
        return model == other.model &&
            messages == other.messages &&
            systemPrompt == other.systemPrompt &&
            maxOutputTokens == other.maxOutputTokens &&
            effort == other.effort
    }

    override fun hashCode(): Int {
        var result = model.hashCode()
        result = 31 * result + messages.hashCode()
        result = 31 * result + (systemPrompt?.hashCode() ?: 0)
        result = 31 * result + maxOutputTokens
        result = 31 * result + (effort?.hashCode() ?: 0)
        return result
    }

    /** 列出模型、訊息、系統指示的長度（`String.length`）、輸出上限與 effort，不含訊息與系統指示的文字。 */
    override fun toString(): String =
        "LKAIChatRequest(model=$model, messages=$messages, systemPromptLength=${systemPrompt?.length}, " +
            "maxOutputTokens=$maxOutputTokens, effort=$effort)"

    /**
     * 檢查所有供應商共同的規則，移植自 Swift 版的 `LKAIChatRequest.validate()`。
     *
     * @throws LKAIException.InvalidRequest 第一個違反的規則，`developerMessage` 說明是哪一條。
     */
    internal fun validate() {
        if (model.isEmpty()) {
            throw LKAIException.InvalidRequest(developerMessage = "model must not be empty")
        }
        if (messages.isEmpty()) {
            throw LKAIException.InvalidRequest(developerMessage = "messages must not be empty")
        }
        if (maxOutputTokens < 1) {
            throw LKAIException.InvalidRequest(developerMessage = "maxOutputTokens must be at least 1")
        }
    }
}
