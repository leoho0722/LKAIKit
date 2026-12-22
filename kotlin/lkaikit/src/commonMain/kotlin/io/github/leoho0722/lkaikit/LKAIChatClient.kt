package io.github.leoho0722.lkaikit

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.flow.takeWhile

/**
 * 和供應商無關的對話介面，App 只面對這個介面。
 *
 * App 的測試可以實作 [stream] 建立替身，例如回傳 `flowOf(...)`；[invoke] 用預設實作即可。
 */
public interface LKAIChatClient {

    /**
     * 串流取得回答。
     *
     * 回傳冷的 [Flow]：呼叫這個方法不送出請求，每次收集送出一次請求。收集時依序交出
     * [LKAIChatStreamEvent.TextDelta]，最後交出一次 [LKAIChatStreamEvent.Finished] 後結束，不再讀取回應。
     *
     * 失敗時以 [LKAIException] 結束，已交出的文字不收回。收集的 coroutine 被取消時，HTTP 請求跟著中斷，
     * `CancellationException` 原樣傳遞；收集端自己丟出的例外也原樣傳遞，不換成 [LKAIException]。
     *
     * @param request 要送出的對話請求。
     * @return 依序交出事件的冷 [Flow]。
     */
    public fun stream(request: LKAIChatRequest): Flow<LKAIChatStreamEvent>

    /**
     * 等回答結束後一次取得完整的文字。
     *
     * 預設實作收集 [stream]、依序串接每段文字，收到 [LKAIChatStreamEvent.Finished] 時回傳。
     * 串流丟出的 [LKAIException]（包含 [LKAIException.Refused]）原樣丟出，不回傳之前收到的文字。
     *
     * @param request 要送出的對話請求。
     * @return 串接好的文字與結束資訊。
     * @throws LKAIException.InvalidResponse 串流沒有交出結束事件就結束時，`reason` 是 `Stream ended before a finish event`。
     */
    public suspend fun invoke(request: LKAIChatRequest): LKAIChatResponse {
        val text = StringBuilder()
        var completion: LKAIChatCompletion? = null
        stream(request)
            .takeWhile { event ->
                when (event) {
                    is LKAIChatStreamEvent.TextDelta -> text.append(event.text)
                    is LKAIChatStreamEvent.Finished -> completion = event.completion
                }
                // 收到結束事件就停止收集，之後的事件不串接
                event !is LKAIChatStreamEvent.Finished
            }
            .collect()
        val finished = completion ?: throw LKAIException.InvalidResponse(reason = "Stream ended before a finish event")
        return LKAIChatResponse(text = text.toString(), completion = finished)
    }
}
