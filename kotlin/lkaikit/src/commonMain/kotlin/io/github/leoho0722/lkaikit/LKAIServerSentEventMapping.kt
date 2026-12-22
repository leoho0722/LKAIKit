package io.github.leoho0722.lkaikit

/**
 * 一條串流的事件對應狀態：把供應商的 SSE 事件依序對應成對話事件，並判斷串流何時結束。
 * 移植自 Swift 版的 `LKAIServerSentEventMapping`；每條串流各用一份，不共用。
 */
internal interface LKAIServerSentEventMapping {

    /**
     * 處理一則 SSE 事件。
     *
     * @param event 依序收到的一則事件。
     * @return 要依序交出的對話事件，可以是空的；[LKAIChatStreamEvent.Finished] 一定是最後一個。
     * @throws LKAIException 事件格式錯誤、服務在串流中回報錯誤，或結束原因要以錯誤表示時。
     */
    fun handle(event: LKAIServerSentEvent): List<LKAIChatStreamEvent>
}
