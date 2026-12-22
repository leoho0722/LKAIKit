package io.github.leoho0722.lkaikit.anthropic

import io.github.leoho0722.lkaikit.LKAIChatCompletion
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIServerSentEventMapping
import io.github.leoho0722.lkaikit.LKAIUsage

/**
 * 一條 Messages API 串流的事件對應狀態：記錄回應的模型、結束原因與用量，在 `message_stop` 時交出結束事件。
 * 移植自 Swift 版的 `LKAnthropicStreamState`；`fallback` 區塊不改變回應的模型。
 */
internal class LKAnthropicStreamState : LKAIServerSentEventMapping {

    /** `message_start` 回報的模型。 */
    private var respondingModel: String? = null

    /** 最後一個不是 `null` 的 `stop_reason`。 */
    private var stopReason: String? = null

    /** 和 [stopReason] 同一個事件的 `stop_details.category`。 */
    private var refusalCategory: String? = null

    private var inputTokens: Int? = null
    private var cacheCreationInputTokens: Int? = null
    private var cacheReadInputTokens: Int? = null
    private var outputTokens: Int? = null
    private var thinkingTokens: Int? = null

    override fun handle(event: LKAIServerSentEvent): List<LKAIChatStreamEvent> =
        when (val streamEvent = LKAnthropicStreamEvent.decode(event.data)) {
            is LKAnthropicStreamEvent.MessageStart -> {
                streamEvent.model?.let { respondingModel = it }
                merge(streamEvent.usage)
                emptyList()
            }
            is LKAnthropicStreamEvent.TextDelta -> listOf(LKAIChatStreamEvent.TextDelta(streamEvent.text))
            is LKAnthropicStreamEvent.MessageDelta -> {
                if (streamEvent.stopReason != null) {
                    stopReason = streamEvent.stopReason
                    refusalCategory = streamEvent.refusalCategory
                }
                merge(streamEvent.usage)
                emptyList()
            }
            LKAnthropicStreamEvent.MessageStop -> listOf(LKAIChatStreamEvent.Finished(makeCompletion()))
            is LKAnthropicStreamEvent.Error -> throw streamEvent.body.streamException()
            LKAnthropicStreamEvent.Ignored -> emptyList()
        }

    private fun makeCompletion(): LKAIChatCompletion = LKAIChatCompletion(
        finishReason = makeFinishReason(),
        usage = makeUsage(),
        respondingModel = respondingModel,
    )

    private fun makeFinishReason(): LKAIFinishReason = when (val reason = stopReason) {
        null -> throw LKAIException.InvalidResponse(reason = "The stream reported no stop reason")
        "end_turn", "stop_sequence" -> LKAIFinishReason.COMPLETED
        "max_tokens" -> LKAIFinishReason.MAX_OUTPUT_TOKENS
        "model_context_window_exceeded" -> LKAIFinishReason.CONTEXT_WINDOW_EXCEEDED
        "refusal" -> throw LKAIException.Refused(detail = refusalCategory)
        else -> throw LKAIException.InvalidResponse(reason = "Unexpected stop reason: $reason")
    }

    /** 沒有回報輸入或輸出的 token 數時為 `null`；輸入包含建立與讀取快取的 token 數，沒有回報的算 0。 */
    private fun makeUsage(): LKAIUsage? {
        val input = inputTokens ?: return null
        val output = outputTokens ?: return null
        return LKAIUsage(
            inputTokens = input + (cacheCreationInputTokens ?: 0) + (cacheReadInputTokens ?: 0),
            outputTokens = output,
            cachedInputTokens = cacheReadInputTokens,
            reasoningOutputTokens = thinkingTokens,
        )
    }

    /** 後回報的值取代先前的值；沒有回報或是 `null` 的欄位保留先前的值。 */
    private fun merge(usage: LKAnthropicStreamEvent.Usage?) {
        if (usage == null) return
        inputTokens = usage.inputTokens ?: inputTokens
        cacheCreationInputTokens = usage.cacheCreationInputTokens ?: cacheCreationInputTokens
        cacheReadInputTokens = usage.cacheReadInputTokens ?: cacheReadInputTokens
        outputTokens = usage.outputTokens ?: outputTokens
        thinkingTokens = usage.thinkingTokens ?: thinkingTokens
    }
}
