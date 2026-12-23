package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIChatCompletion
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIJsonObjectReader
import io.github.leoho0722.lkaikit.LKAIServerSentEvent
import io.github.leoho0722.lkaikit.LKAIServerSentEventMapping

/** 一條 Interactions API 串流的事件對應狀態；目前只認得狀態 `completed` 的 `interaction.completed`。 */
internal class LKGeminiStreamState : LKAIServerSentEventMapping {

    override fun handle(event: LKAIServerSentEvent): List<LKAIChatStreamEvent> {
        val data = LKAIJsonObjectReader.parse(event.data, path = "event")
        if (data.requiredString("event_type") != "interaction.completed") return emptyList()
        val completion = LKAIChatCompletion(LKAIFinishReason.COMPLETED, usage = null, respondingModel = null)
        return listOf(LKAIChatStreamEvent.Finished(completion))
    }
}
