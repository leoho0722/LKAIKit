package io.github.leoho0722.lkaikit.anthropic

import io.github.leoho0722.lkaikit.LKAIChatCompletion
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIUsage
import kotlinx.serialization.json.JsonPrimitive

/** Anthropic Messages API 串流各種事件的建構函式，JSON 照抄 Swift 版的 `LKAIServerSentEvent+AnthropicEvents`。 */
internal object LKAnthropicTestEvents {

    /** `message_start` 預設的模型。 */
    const val DEFAULT_MODEL = "claude-opus-5-5"

    /** `message_start`：一則還沒有內容的助理訊息；[usage] 是 `usage` 的 JSON，`null` 表示不放這個鍵。 */
    fun messageStart(model: String = DEFAULT_MODEL, usage: String? = null): LKAIServerSentEvent = LKAIServerSentEvent(
        event = "message_start",
        data = """{"type":"message_start","message":{"id":"msg_1","type":"message","role":"assistant","content":[],""" +
            """"model":"$model","stop_reason":null,"stop_sequence":null${optionalField("usage", usage)}}}""",
    )

    /** `message_start`：訊息沒有 `model` 鍵。 */
    fun messageStartWithoutModel(): LKAIServerSentEvent = LKAIServerSentEvent(
        event = "message_start",
        data = """{"type":"message_start","message":{"id":"msg_1","type":"message","role":"assistant","content":[]}}""",
    )

    /** 開始一個文字區塊的 `content_block_start`。 */
    fun textBlockStart(index: Int = 0): LKAIServerSentEvent = LKAIServerSentEvent(
        event = "content_block_start",
        data = """{"type":"content_block_start","index":$index,"content_block":{"type":"text","text":""}}""",
    )

    /** 一段文字的 `content_block_delta`，文字以 JSON 字串跳脫。 */
    fun textDelta(text: String, index: Int = 0): LKAIServerSentEvent = LKAIServerSentEvent(
        event = "content_block_delta",
        data = """{"type":"content_block_delta","index":$index,"delta":{"type":"text_delta","text":${JsonPrimitive(text)}}}""",
    )

    /** 結束一個區塊的 `content_block_stop`。 */
    fun blockStop(index: Int = 0): LKAIServerSentEvent = LKAIServerSentEvent(
        event = "content_block_stop",
        data = """{"type":"content_block_stop","index":$index}""",
    )

    /**
     * `message_delta`：[stopReason] 為 `null` 時寫成 null；[stopDetails] 與 [usage] 是 JSON，`null` 表示不放這個鍵。
     */
    fun messageDelta(stopReason: String?, stopDetails: String? = null, usage: String? = null): LKAIServerSentEvent {
        val stopReasonJson = stopReason?.let { "\"$it\"" } ?: "null"
        return LKAIServerSentEvent(
            event = "message_delta",
            data = """{"type":"message_delta","delta":{"stop_reason":$stopReasonJson,"stop_sequence":null""" +
                """${optionalField("stop_details", stopDetails)}}${optionalField("usage", usage)}}""",
        )
    }

    /** `message_stop`。 */
    fun messageStop(): LKAIServerSentEvent = LKAIServerSentEvent(event = "message_stop", data = """{"type":"message_stop"}""")

    /** 開始一個思考區塊的 `content_block_start`。 */
    fun thinkingBlockStart(index: Int = 0): LKAIServerSentEvent = LKAIServerSentEvent(
        event = "content_block_start",
        data = """{"type":"content_block_start","index":$index,"content_block":{"type":"thinking","thinking":""}}""",
    )

    /** 思考內容為空的 `content_block_delta`。 */
    fun thinkingDelta(index: Int = 0): LKAIServerSentEvent = LKAIServerSentEvent(
        event = "content_block_delta",
        data = """{"type":"content_block_delta","index":$index,"delta":{"type":"thinking_delta","thinking":""}}""",
    )

    /** 思考簽章的 `content_block_delta`。 */
    fun signatureDelta(index: Int = 0): LKAIServerSentEvent = LKAIServerSentEvent(
        event = "content_block_delta",
        data = """{"type":"content_block_delta","index":$index,"delta":{"type":"signature_delta","signature":"sig"}}""",
    )

    /** `ping`。 */
    fun ping(): LKAIServerSentEvent = LKAIServerSentEvent(event = "ping", data = """{"type": "ping"}""")

    /** 開始一個備援區塊的 `content_block_start`，從 [from] 切換到 [to]。 */
    fun fallbackBlockStart(index: Int, from: String, to: String): LKAIServerSentEvent = LKAIServerSentEvent(
        event = "content_block_start",
        data = """{"type":"content_block_start","index":$index,"content_block":{"type":"fallback",""" +
            """"from":{"model":"$from"},"to":{"model":"$to"}}}""",
    )

    /** 一則完整的回答：開頭、一個文字區塊的每段文字、結束原因與 `message_stop`。 */
    fun completeStream(vararg texts: String, stopReason: String = "end_turn"): List<LKAIServerSentEvent> =
        listOf(messageStart(), textBlockStart()) +
            texts.map { textDelta(it) } +
            listOf(blockStop(), messageDelta(stopReason), messageStop())

    /** 預期的結束事件；模型預設是 `message_start` 預設的模型。 */
    fun finished(
        finishReason: LKAIFinishReason,
        usage: LKAIUsage? = null,
        respondingModel: String? = DEFAULT_MODEL,
    ): LKAIChatStreamEvent = LKAIChatStreamEvent.Finished(LKAIChatCompletion(finishReason, usage, respondingModel))

    private fun optionalField(key: String, json: String?): String = json?.let { ""","$key":$it""" } ?: ""
}
