package io.github.leoho0722.lkaikit.openai

import io.github.leoho0722.lkaikit.LKAIChatCompletion
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIUsage
import kotlinx.serialization.json.JsonPrimitive

/** OpenAI Responses API 串流各種事件的建構函式，JSON 照抄 Swift 版的 `LKAIServerSentEvent+OpenAIEvents`。 */
internal object LKOpenAITestEvents {

    /** `response.completed` 與 `response.incomplete` 預設的模型。 */
    const val DEFAULT_MODEL = "gpt-6-luna-2026-09-01"

    /** `response.created`。 */
    fun responseCreated(): LKAIServerSentEvent = event(
        """{"type":"response.created","response":{"id":"resp_1","object":"response","status":"in_progress",""" +
            """"model":"gpt-6-luna","output":[],"usage":null},"sequence_number":0}""",
    )

    /** `response.in_progress`。 */
    fun responseInProgress(): LKAIServerSentEvent = event(
        """{"type":"response.in_progress","response":{"id":"resp_1","object":"response","status":"in_progress",""" +
            """"model":"gpt-6-luna","output":[],"usage":null},"sequence_number":1}""",
    )

    /** `response.output_item.added`。 */
    fun outputItemAdded(): LKAIServerSentEvent = event(
        """{"type":"response.output_item.added","output_index":0,"item":{"id":"msg_1","type":"message",""" +
            """"status":"in_progress","role":"assistant","content":[]},"sequence_number":2}""",
    )

    /** 推理摘要的一段文字。 */
    fun reasoningSummaryTextDelta(text: String): LKAIServerSentEvent = event(
        """{"type":"response.reasoning_summary_text.delta","item_id":"rs_1","output_index":0,"summary_index":0,""" +
            """"delta":${JsonPrimitive(text)},"sequence_number":3}""",
    )

    /** 回答的一段文字。 */
    fun outputTextDelta(text: String): LKAIServerSentEvent = event(
        """{"type":"response.output_text.delta","item_id":"msg_1","output_index":0,"content_index":0,""" +
            """"delta":${JsonPrimitive(text)},"sequence_number":4,"logprobs":[],"obfuscation":"a1b2c3"}""",
    )

    /** 回答的文字結束，帶著完整的文字。 */
    fun outputTextDone(): LKAIServerSentEvent = event(
        """{"type":"response.output_text.done","item_id":"msg_1","output_index":0,"content_index":0,"text":"Hello",""" +
            """"sequence_number":6,"logprobs":[]}""",
    )

    /** 拒答的一段文字。 */
    fun refusalDelta(text: String): LKAIServerSentEvent = event(
        """{"type":"response.refusal.delta","item_id":"msg_1","output_index":0,"content_index":0,""" +
            """"delta":${JsonPrimitive(text)},"sequence_number":1}""",
    )

    /** 拒答結束，帶著完整的拒答文字。 */
    fun refusalDone(text: String): LKAIServerSentEvent = event(
        """{"type":"response.refusal.done","item_id":"msg_1","output_index":0,"content_index":0,""" +
            """"refusal":${JsonPrimitive(text)},"sequence_number":1}""",
    )

    /** `response.completed`；[usage] 是 `usage` 的 JSON，`null` 表示不放這個鍵。 */
    fun responseCompleted(usage: String? = null): LKAIServerSentEvent = event(
        """{"type":"response.completed","response":{"id":"resp_1","object":"response","status":"completed",""" +
            """"model":"$DEFAULT_MODEL","output":[{"id":"msg_1","type":"message","status":"completed",""" +
            """"role":"assistant","content":[{"type":"output_text","text":"Hello","annotations":[]}]}]""" +
            """${optionalField("usage", usage)}},"sequence_number":7}""",
    )

    /** `response.incomplete`；[reason] 是 `incomplete_details.reason`，`null` 表示不放 `incomplete_details`。 */
    fun responseIncomplete(reason: String?): LKAIServerSentEvent = event(
        """{"type":"response.incomplete","response":{"id":"resp_1","object":"response","status":"incomplete",""" +
            """"model":"$DEFAULT_MODEL","output":[]""" +
            """${optionalField("incomplete_details", reason?.let { """{"reason":"$it"}""" })}},"sequence_number":8}""",
    )

    /** `response.failed`；[error] 是 `error` 的 JSON，`null` 表示不放這個鍵。 */
    fun responseFailed(error: String?): LKAIServerSentEvent = event(
        """{"type":"response.failed","response":{"id":"resp_1","object":"response","status":"failed",""" +
            """"model":"$DEFAULT_MODEL","output":[],"usage":null${optionalField("error", error)}},"sequence_number":9}""",
    )

    /** 一則完整的回答：開頭的事件、每段文字與 `response.completed`。 */
    fun completeStream(vararg texts: String): List<LKAIServerSentEvent> =
        listOf(responseCreated(), outputItemAdded()) + texts.map(::outputTextDelta) + responseCompleted()

    /** 以 [data] 為資料的事件；事件名稱刻意不是 `type`，因為 client 不看它。 */
    fun event(data: String): LKAIServerSentEvent = LKAIServerSentEvent(event = "message", data = data)

    /** 預期的結束事件；模型預設是 [DEFAULT_MODEL]。 */
    fun finished(
        finishReason: LKAIFinishReason,
        usage: LKAIUsage? = null,
        respondingModel: String? = DEFAULT_MODEL,
    ): LKAIChatStreamEvent = LKAIChatStreamEvent.Finished(LKAIChatCompletion(finishReason, usage, respondingModel))

    private fun optionalField(key: String, json: String?): String = json?.let { ""","$key":$it""" } ?: ""
}
