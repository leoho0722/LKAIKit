package io.github.leoho0722.lkaikit.openai

import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIJsonFormatException
import io.github.leoho0722.lkaikit.LKAIJsonObjectReader
import io.github.leoho0722.lkaikit.LKAIUsage

/**
 * Responses API 串流中用得到的事件，以 `data` 的 `type` 欄位辨識，不看 SSE 的事件名稱。
 * 移植自 Swift 版的 `LKOpenAIStreamEvent`。
 *
 * 和 Swift 版不同：`response` 物件的欄位只在該事件用得到時才讀，其他欄位的型別不符不影響結果，
 * 服務回報的錯誤原因才不會被無關的欄位蓋掉。
 */
internal sealed class LKOpenAIStreamEvent {

    /** `response.output_text.delta` 的一段文字。 */
    class OutputTextDelta(val text: String) : LKOpenAIStreamEvent()

    /** `response.refusal.delta` 的一段拒答文字。 */
    class RefusalDelta(val text: String) : LKOpenAIStreamEvent()

    /** `response.refusal.done` 帶著的完整拒答文字。 */
    class RefusalDone(val text: String) : LKOpenAIStreamEvent()

    /** `response.completed`：回答完成；[model] 與 [usage] 沒有回報時為 `null`。 */
    class Completed(val model: String?, val usage: LKAIUsage?) : LKOpenAIStreamEvent()

    /** `response.incomplete`：回答沒有完成；[reason] 是 `incomplete_details.reason`，沒有時為 `null`。 */
    class Incomplete(val model: String?, val usage: LKAIUsage?, val reason: String?) : LKOpenAIStreamEvent()

    /** `error` 事件或 `response.failed`：服務在串流中回報的錯誤。 */
    class Failed(val error: LKOpenAIErrorBody) : LKOpenAIStreamEvent()

    /** 不交出任何對話事件的事件，例如生命週期、推理摘要與不認得的類型。 */
    data object Ignored : LKOpenAIStreamEvent()

    companion object {

        /**
         * 解碼一則事件的 `data`。
         *
         * @param data SSE 事件的資料。
         * @return 解碼出的事件。
         * @throws LKAIException.InvalidResponse 格式錯誤時，`reason` 以 `Malformed stream event` 開頭，只說明欄位與規則，不含事件的內容。
         */
        fun decode(data: String): LKOpenAIStreamEvent = try {
            decode(LKAIJsonObjectReader.parse(data, path = "event"))
        } catch (error: LKAIJsonFormatException) {
            throw LKAIException.InvalidResponse(reason = "Malformed stream event: ${error.detail}")
        }

        private fun decode(event: LKAIJsonObjectReader): LKOpenAIStreamEvent = when (event.requiredString("type")) {
            "response.output_text.delta" -> OutputTextDelta(text = event.requiredString("delta"))
            "response.refusal.delta" -> RefusalDelta(text = event.requiredString("delta"))
            "response.refusal.done" -> RefusalDone(text = event.requiredString("refusal"))
            "response.completed" -> {
                val response = event.requiredObject("response")
                Completed(model = response.optionalString("model"), usage = decodeUsage(response))
            }
            "response.incomplete" -> {
                val response = event.requiredObject("response")
                Incomplete(
                    model = response.optionalString("model"),
                    usage = decodeUsage(response),
                    reason = response.optionalObject("incomplete_details")?.optionalString("reason"),
                )
            }
            "response.failed" -> {
                val response = event.requiredObject("response")
                Failed(error = LKOpenAIErrorBody.decodeFailedResponse(response.optionalObject("error")))
            }
            "error" -> Failed(error = LKOpenAIErrorBody.decodeErrorEvent(event))
            else -> Ignored
        }

        /** 讀取 `response.usage`；沒有這個物件，或沒有輸入或輸出的 token 數時為 `null`。欄位先全部讀完，型別不符時一律是格式錯誤。 */
        private fun decodeUsage(response: LKAIJsonObjectReader): LKAIUsage? {
            val usage = response.optionalObject("usage") ?: return null
            val inputTokens = usage.optionalInt("input_tokens")
            val outputTokens = usage.optionalInt("output_tokens")
            val cachedInputTokens = usage.optionalObject("input_tokens_details")?.optionalInt("cached_tokens")
            val reasoningOutputTokens = usage.optionalObject("output_tokens_details")?.optionalInt("reasoning_tokens")
            if (inputTokens == null || outputTokens == null) return null
            return LKAIUsage(
                inputTokens = inputTokens,
                outputTokens = outputTokens,
                cachedInputTokens = cachedInputTokens,
                reasoningOutputTokens = reasoningOutputTokens,
            )
        }
    }
}
