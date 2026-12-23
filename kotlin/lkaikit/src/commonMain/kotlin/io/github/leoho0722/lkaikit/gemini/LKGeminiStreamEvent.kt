package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIJsonFormatException
import io.github.leoho0722.lkaikit.LKAIJsonObjectReader
import io.github.leoho0722.lkaikit.LKAIUsage

/**
 * Interactions API 串流中用得到的事件，以 `data` 的 `event_type` 欄位辨識，不看 SSE 的事件名稱。
 * 移植自 Swift 版的 `LKGeminiStreamEvent`。
 *
 * 和 Swift 版不同：`model` 與 `usage` 只在狀態是 `completed` 或 `incomplete` 時才讀，其他狀態的這兩個欄位型別不符時
 * 不影響結果，服務回報的錯誤原因才不會被無關的欄位蓋掉。
 */
internal sealed class LKGeminiStreamEvent {

    /**
     * `step.start`：一個步驟開始。
     *
     * @param index 步驟的序號，之後的 `step.delta` 靠它找到所屬的步驟。
     * @param isModelOutput 是不是回答步驟，也就是 `step.type` 是 `model_output`。
     * @param texts 回答步驟開始時就帶著的文字；不是回答步驟或沒有 `content` 時是空的。
     */
    class StepStart(val index: Int, val isModelOutput: Boolean, val texts: List<String>) : LKGeminiStreamEvent()

    /** `step.delta`：[index] 步驟的增量；[text] 是增量的文字，增量類型不是 `text` 時為 `null`。 */
    class StepDelta(val index: Int, val text: String?) : LKGeminiStreamEvent()

    /**
     * `interaction.completed`：互動結束，狀態不是 `failed`。
     *
     * @param status 結束的狀態，沒有時為 `null`。
     * @param model 實際回應的模型；沒有回報，或狀態不是 `completed`、`incomplete` 時為 `null`。
     * @param usage 用量；沒有回報，或狀態不是 `completed`、`incomplete` 時為 `null`。
     */
    class Completed(val status: String?, val model: String?, val usage: LKAIUsage?) : LKGeminiStreamEvent()

    /** `error` 事件，或狀態是 `failed` 的 `interaction.completed`：服務在串流中回報的錯誤。 */
    class Failed(val error: LKGeminiErrorBody) : LKGeminiStreamEvent()

    /** 不交出任何對話事件的事件，例如生命週期、`step.stop` 與不認得的類型。 */
    data object Ignored : LKGeminiStreamEvent()

    companion object {

        /**
         * 解碼一則事件的 `data`。
         *
         * @param data SSE 事件的資料。
         * @return 解碼出的事件。
         * @throws LKAIException.InvalidResponse 格式錯誤時，`reason` 以 `Malformed stream event` 開頭，只說明欄位與規則，不含事件的內容。
         */
        fun decode(data: String): LKGeminiStreamEvent = try {
            decode(LKAIJsonObjectReader.parse(data, path = "event"))
        } catch (error: LKAIJsonFormatException) {
            throw LKAIException.InvalidResponse(reason = "Malformed stream event: ${error.detail}")
        }

        private fun decode(event: LKAIJsonObjectReader): LKGeminiStreamEvent = when (event.requiredString("event_type")) {
            "step.start" -> decodeStepStart(index = event.requiredInt("index"), step = event.requiredObject("step"))
            "step.delta" -> StepDelta(index = event.requiredInt("index"), text = decodeText(event.requiredObject("delta")))
            "interaction.completed" -> decodeInteraction(event.requiredObject("interaction"))
            "error" -> Failed(error = LKGeminiErrorBody.decode(event.requiredObject("error")))
            else -> Ignored
        }

        /** 只有回答步驟才讀 `content`；其他步驟的 `content` 可以是別的形狀，例如搜尋步驟是物件。 */
        private fun decodeStepStart(index: Int, step: LKAIJsonObjectReader): StepStart {
            val isModelOutput = step.requiredString("type") == "model_output"
            val content = if (isModelOutput) step.optionalObjectList("content").orEmpty() else emptyList()
            return StepStart(index = index, isModelOutput = isModelOutput, texts = content.mapNotNull(::decodeText))
        }

        /** 一段帶 `type` 的內容的文字；類型不是 `text` 時不讀文字，回傳 `null`。 */
        private fun decodeText(part: LKAIJsonObjectReader): String? =
            if (part.requiredString("type") == "text") part.requiredString("text") else null

        private fun decodeInteraction(interaction: LKAIJsonObjectReader): LKGeminiStreamEvent =
            when (val status = interaction.optionalString("status")) {
                "completed", "incomplete" ->
                    Completed(status = status, model = interaction.optionalString("model"), usage = decodeUsage(interaction))
                "failed" -> Failed(error = LKGeminiErrorBody.decode(interaction.optionalObjectList("errors")?.firstOrNull()))
                else -> Completed(status = status, model = null, usage = null)
            }

        /**
         * 讀取 `interaction.usage`；沒有這個物件，或沒有輸入或輸出的 token 數時為 `null`。欄位先全部讀完，型別不符時一律是格式錯誤。
         *
         * `total_output_tokens` 不含思考，所以輸出的 token 數要加上 `total_thought_tokens`。
         */
        private fun decodeUsage(interaction: LKAIJsonObjectReader): LKAIUsage? {
            val usage = interaction.optionalObject("usage") ?: return null
            val inputTokens = usage.optionalInt("total_input_tokens")
            val outputTokens = usage.optionalInt("total_output_tokens")
            val cachedTokens = usage.optionalInt("total_cached_tokens")
            val thoughtTokens = usage.optionalInt("total_thought_tokens")
            if (inputTokens == null || outputTokens == null) return null
            return LKAIUsage(
                inputTokens = inputTokens,
                outputTokens = outputTokens + (thoughtTokens ?: 0),
                cachedInputTokens = cachedTokens,
                reasoningOutputTokens = thoughtTokens,
            )
        }
    }
}
