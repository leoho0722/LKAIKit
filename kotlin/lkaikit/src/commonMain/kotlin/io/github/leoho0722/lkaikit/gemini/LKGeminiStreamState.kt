package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIChatCompletion
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIServerSentEventMapping

/**
 * 一條 Interactions API 串流的事件對應狀態：記錄哪些步驟是回答，只交出它們的文字，在 `interaction.completed` 時結束。
 * 移植自 Swift 版的 `LKGeminiStreamState`；共同流程在結束事件或錯誤之後就停止讀取，不會再處理之後的事件。
 */
internal class LKGeminiStreamState : LKAIServerSentEventMapping {

    /** 類型是 `model_output` 的步驟的序號；同一個序號以其他類型重新開始時移除。 */
    private val modelOutputIndexes = mutableSetOf<Int>()

    override fun handle(event: LKAIServerSentEvent): List<LKAIChatStreamEvent> =
        when (val streamEvent = LKGeminiStreamEvent.decode(event.data)) {
            is LKGeminiStreamEvent.StepStart -> {
                if (streamEvent.isModelOutput) {
                    modelOutputIndexes += streamEvent.index
                } else {
                    modelOutputIndexes -= streamEvent.index
                }
                streamEvent.texts.map { LKAIChatStreamEvent.TextDelta(it) }
            }
            is LKGeminiStreamEvent.StepDelta -> {
                val text = streamEvent.text.takeIf { streamEvent.index in modelOutputIndexes }
                if (text == null) emptyList() else listOf(LKAIChatStreamEvent.TextDelta(text))
            }
            is LKGeminiStreamEvent.Completed -> {
                val completion = LKAIChatCompletion(
                    finishReason = makeFinishReason(streamEvent.status),
                    usage = streamEvent.usage,
                    respondingModel = streamEvent.model,
                )
                listOf(LKAIChatStreamEvent.Finished(completion))
            }
            is LKGeminiStreamEvent.Failed -> throw streamEvent.error.streamException()
            LKGeminiStreamEvent.Ignored -> emptyList()
        }

    /** 互動狀態對應的結束原因；塞滿 context window 時服務回報的也是 `incomplete`，分不出來。 */
    private fun makeFinishReason(status: String?): LKAIFinishReason = when (status) {
        null -> throw LKAIException.InvalidResponse(reason = "The interaction completed without a status")
        "completed" -> LKAIFinishReason.COMPLETED
        "incomplete" -> LKAIFinishReason.MAX_OUTPUT_TOKENS
        else -> throw LKAIException.InvalidResponse(reason = "Unexpected interaction status: $status")
    }
}
