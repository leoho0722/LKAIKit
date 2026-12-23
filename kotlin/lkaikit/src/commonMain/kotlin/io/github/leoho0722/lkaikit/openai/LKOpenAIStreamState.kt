package io.github.leoho0722.lkaikit.openai

import io.github.leoho0722.lkaikit.LKAIChatCompletion
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIServerSentEventMapping
import io.github.leoho0722.lkaikit.LKAIUsage

/**
 * 一條 Responses API 串流的事件對應狀態：累積拒答文字，在第一個結束事件決定結果。
 * 移植自 Swift 版的 `LKOpenAIStreamState`；共同流程在結束事件或錯誤之後就停止讀取，不會再處理之後的事件。
 */
internal class LKOpenAIStreamState : LKAIServerSentEventMapping {

    /** `response.refusal.delta` 依序串接的文字。 */
    private val refusalDeltaText = StringBuilder()

    /** `response.refusal.done` 依序串接的文字；只在沒有收到任何 delta 文字時使用，兩者帶的是同一段拒答。 */
    private val refusalDoneText = StringBuilder()

    override fun handle(event: LKAIServerSentEvent): List<LKAIChatStreamEvent> =
        when (val streamEvent = LKOpenAIStreamEvent.decode(event.data)) {
            is LKOpenAIStreamEvent.OutputTextDelta -> listOf(LKAIChatStreamEvent.TextDelta(streamEvent.text))
            is LKOpenAIStreamEvent.RefusalDelta -> {
                refusalDeltaText.append(streamEvent.text)
                emptyList()
            }
            is LKOpenAIStreamEvent.RefusalDone -> {
                refusalDoneText.append(streamEvent.text)
                emptyList()
            }
            is LKOpenAIStreamEvent.Completed -> {
                throwIfRefused()
                listOf(makeFinished(LKAIFinishReason.COMPLETED, streamEvent.usage, streamEvent.model))
            }
            is LKOpenAIStreamEvent.Incomplete -> {
                throwIfRefused()
                listOf(makeFinished(makeFinishReason(streamEvent.reason), streamEvent.usage, streamEvent.model))
            }
            is LKOpenAIStreamEvent.Failed -> throw streamEvent.error.streamException()
            LKOpenAIStreamEvent.Ignored -> emptyList()
        }

    /** 收到過拒答文字時，不論回答完成或達到上限都是拒答。 */
    private fun throwIfRefused() {
        val refusalText = refusalDeltaText.ifEmpty { refusalDoneText }
        if (refusalText.isNotEmpty()) {
            throw LKAIException.Refused(detail = refusalText.toString())
        }
    }

    private fun makeFinished(
        finishReason: LKAIFinishReason,
        usage: LKAIUsage?,
        respondingModel: String?,
    ): LKAIChatStreamEvent = LKAIChatStreamEvent.Finished(
        LKAIChatCompletion(finishReason = finishReason, usage = usage, respondingModel = respondingModel),
    )

    /** `incomplete_details.reason` 對應的結束原因；塞滿 context window 時服務回報的也是 `max_output_tokens`，分不出來。 */
    private fun makeFinishReason(incompleteReason: String?): LKAIFinishReason = when (incompleteReason) {
        null -> throw LKAIException.InvalidResponse(reason = "The response was incomplete without a reason")
        "max_output_tokens" -> LKAIFinishReason.MAX_OUTPUT_TOKENS
        "content_filter" -> throw LKAIException.Refused(detail = "content_filter")
        else -> throw LKAIException.InvalidResponse(reason = "Unexpected incomplete reason: $incompleteReason")
    }
}
