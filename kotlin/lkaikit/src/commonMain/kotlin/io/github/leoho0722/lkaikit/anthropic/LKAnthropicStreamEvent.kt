package io.github.leoho0722.lkaikit.anthropic

import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIJsonFormatException
import io.github.leoho0722.lkaikit.LKAIJsonObjectReader

/**
 * Messages API 串流中用得到的事件，以 `data` 的 `type` 欄位辨識，不看 SSE 的事件名稱。
 * 移植自 Swift 版的 `LKAnthropicStreamEvent`，欄位缺少或型別不符的判斷與 Swift 的解碼規則相同；
 * `fallback` 區塊不移植（Kotlin 版沒有拒答備援），和其他內容區塊一樣略過。
 */
internal sealed class LKAnthropicStreamEvent {

    /** `message_start`：回應的模型與開頭的用量。 */
    class MessageStart(val model: String?, val usage: Usage?) : LKAnthropicStreamEvent()

    /** `text_delta` 的一段文字。 */
    class TextDelta(val text: String) : LKAnthropicStreamEvent()

    /** `message_delta`：結束原因、拒答類別與累計的用量。 */
    class MessageDelta(val stopReason: String?, val refusalCategory: String?, val usage: Usage?) : LKAnthropicStreamEvent()

    /** `message_stop`：回答結束。 */
    data object MessageStop : LKAnthropicStreamEvent()

    /** `error`：服務在串流中回報的錯誤。 */
    class Error(val body: LKAnthropicErrorBody) : LKAnthropicStreamEvent()

    /** 不交出任何對話事件的事件，例如 `ping`、`content_block_stop`、思考內容與不認得的類型。 */
    data object Ignored : LKAnthropicStreamEvent()

    /** 事件回報的 token 數；沒有回報或是 `null` 的欄位為 `null`。 */
    class Usage(
        val inputTokens: Int?,
        val cacheCreationInputTokens: Int?,
        val cacheReadInputTokens: Int?,
        val outputTokens: Int?,
        val thinkingTokens: Int?,
    )

    companion object {

        /**
         * 解碼一則事件的 `data`。
         *
         * @param data SSE 事件的資料。
         * @return 解碼出的事件。
         * @throws LKAIException.InvalidResponse 格式錯誤時，`reason` 以 `Malformed stream event` 開頭，只說明欄位與規則，不含事件的內容。
         */
        fun decode(data: String): LKAnthropicStreamEvent = try {
            decode(LKAIJsonObjectReader.parse(data, path = "event"))
        } catch (error: LKAIJsonFormatException) {
            throw LKAIException.InvalidResponse(reason = "Malformed stream event: ${error.detail}")
        }

        private fun decode(event: LKAIJsonObjectReader): LKAnthropicStreamEvent = when (event.requiredString("type")) {
            "message_start" -> {
                val message = event.requiredObject("message")
                MessageStart(model = message.optionalString("model"), usage = message.optionalObject("usage")?.let(::decodeUsage))
            }
            "content_block_start" -> {
                // 內容區塊一律略過，但和 Swift 版一樣要求有 type
                event.requiredObject("content_block").requiredString("type")
                Ignored
            }
            "content_block_delta" -> {
                val delta = event.requiredObject("delta")
                if (delta.requiredString("type") == "text_delta") TextDelta(text = delta.requiredString("text")) else Ignored
            }
            "message_delta" -> {
                val usage = event.optionalObject("usage")?.let(::decodeUsage)
                val delta = event.requiredObject("delta")
                MessageDelta(
                    stopReason = delta.optionalString("stop_reason"),
                    refusalCategory = delta.optionalObject("stop_details")?.optionalString("category"),
                    usage = usage,
                )
            }
            "message_stop" -> MessageStop
            "error" -> Error(body = LKAnthropicErrorBody.decode(event.requiredObject("error")))
            else -> Ignored
        }

        private fun decodeUsage(usage: LKAIJsonObjectReader): Usage = Usage(
            inputTokens = usage.optionalInt("input_tokens"),
            cacheCreationInputTokens = usage.optionalInt("cache_creation_input_tokens"),
            cacheReadInputTokens = usage.optionalInt("cache_read_input_tokens"),
            outputTokens = usage.optionalInt("output_tokens"),
            thinkingTokens = usage.optionalObject("output_tokens_details")?.optionalInt("thinking_tokens"),
        )
    }
}
