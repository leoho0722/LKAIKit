package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIChatCompletion
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIUsage
import kotlinx.serialization.json.JsonPrimitive

/** Gemini Interactions API 串流各種事件的建構函式，JSON 照抄 Swift 版的 `LKAIServerSentEvent+GeminiEvents`。 */
internal object LKGeminiTestEvents {

    /** [interactionCompleted] 預設的模型。 */
    const val DEFAULT_MODEL = "gemini-3.5-flash-lite"

    /** `interaction.created`；[model] 為 `null` 時不放這個鍵。 */
    fun interactionCreated(model: String? = null): LKAIServerSentEvent = event(
        """{"event_type":"interaction.created","interaction":{"id":"int_1","status":"in_progress"""" +
            """${optionalField("model", model?.let { "\"$it\"" })}}}""",
    )

    /** `interaction.status_update`。 */
    fun interactionStatusUpdate(status: String): LKAIServerSentEvent =
        event("""{"event_type":"interaction.status_update","interaction_id":"int_1","status":"$status"}""")

    /** `step.start`；[content] 與 [summary] 是 JSON，`null` 表示不放這個鍵。 */
    fun stepStart(index: Int, type: String, content: String? = null, summary: String? = null): LKAIServerSentEvent = event(
        """{"event_type":"step.start","index":$index,"step":{"type":"$type"""" +
            """${optionalField("content", content)}${optionalField("summary", summary)}}}""",
    )

    /** 增量類型是 `text` 的 `step.delta`。 */
    fun stepDelta(index: Int, text: String): LKAIServerSentEvent =
        event("""{"event_type":"step.delta","index":$index,"delta":{"type":"text","text":${JsonPrimitive(text)}}}""")

    /** 增量類型是 `thought_signature` 的 `step.delta`。 */
    fun thoughtSignatureDelta(index: Int): LKAIServerSentEvent = event(
        """{"event_type":"step.delta","index":$index,"delta":{"type":"thought_signature","signature":"c2lnbmF0dXJl"}}""",
    )

    /** 增量類型是 `google_search_result` 的 `step.delta`，`text` 是物件、不是字串。 */
    fun googleSearchResultDelta(index: Int): LKAIServerSentEvent = event(
        """{"event_type":"step.delta","index":$index,"delta":{"type":"google_search_result","text":{"items":[]}}}""",
    )

    /** `step.stop`。 */
    fun stepStop(index: Int): LKAIServerSentEvent = event("""{"event_type":"step.stop","index":$index}""")

    /** `interaction.completed`；[usage] 是 `usage` 的 JSON，`null` 表示不放這個鍵。 */
    fun interactionCompleted(status: String = "completed", usage: String? = null): LKAIServerSentEvent = event(
        """{"event_type":"interaction.completed","interaction":{"id":"int_1","status":"$status",""" +
            """"model":"$DEFAULT_MODEL"${optionalField("usage", usage)}}}""",
    )

    /** `interaction.completed`；[interaction] 是整個 `interaction` 的 JSON，`null` 表示不放這個鍵。 */
    fun interactionCompletedWith(interaction: String?): LKAIServerSentEvent =
        event("""{"event_type":"interaction.completed"${optionalField("interaction", interaction)}}""")

    /** `error`；[error] 是 `error` 物件的 JSON，`null` 表示不放這個鍵。 */
    fun error(error: String?): LKAIServerSentEvent = event("""{"event_type":"error"${optionalField("error", error)}}""")

    /** 一則完整的回答：一個思考步驟、一個回答步驟的每段文字與狀態 `completed` 的 `interaction.completed`。 */
    fun completeStream(vararg texts: String): List<LKAIServerSentEvent> =
        listOf(interactionCreated(), stepStart(0, "thought"), stepStop(0), stepStart(1, "model_output")) +
            texts.map { stepDelta(1, it) } +
            listOf(stepStop(1), interactionCompleted())

    /** 以 [data] 為資料的事件；事件名稱刻意不是 `event_type`，因為 client 不看它。 */
    fun event(data: String): LKAIServerSentEvent = LKAIServerSentEvent(event = "message", data = data)

    /** 預期的結束事件；模型預設是 [DEFAULT_MODEL]。 */
    fun finished(
        finishReason: LKAIFinishReason,
        usage: LKAIUsage? = null,
        respondingModel: String? = DEFAULT_MODEL,
    ): LKAIChatStreamEvent = LKAIChatStreamEvent.Finished(LKAIChatCompletion(finishReason, usage, respondingModel))

    private fun optionalField(key: String, json: String?): String = json?.let { ""","$key":$it""" } ?: ""
}
