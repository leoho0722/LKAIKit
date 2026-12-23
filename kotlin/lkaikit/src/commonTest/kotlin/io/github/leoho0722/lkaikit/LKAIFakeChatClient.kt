package io.github.leoho0722.lkaikit

import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.request.HttpRequestBuilder
import io.ktor.client.request.setBody
import io.ktor.client.request.url
import io.ktor.http.ContentType
import io.ktor.http.Headers
import io.ktor.http.content.TextContent
import kotlinx.coroutines.flow.Flow
import kotlinx.serialization.json.JsonObjectBuilder
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonObject

/**
 * 測試共同流程用的假供應商：和真的供應商一樣以 [makeStream] 驅動，只有格式是最簡單的 JSON。
 *
 * 共同流程的測試用它，不用任何一家真的供應商，所以某一家的格式改變時不影響這些測試。
 * 事件以 [LKAIFakeEvents] 建立；HTTP 400 的錯誤內容是 `{"message":"…"}`，其他錯誤回應都交給預設分類。
 */
internal class LKAIFakeChatClient(engine: HttpClientEngine, apiKey: String = "test-key") : LKAIChatClient {

    private val api = FakeApi(engine, LKAIApiKey(apiKey))

    override fun stream(request: LKAIChatRequest): Flow<LKAIChatStreamEvent> = api.makeStream(request)

    private class FakeApi(
        override val engine: HttpClientEngine,
        override val apiKey: LKAIApiKey,
    ) : LKAIServerSentEventChatStreaming {

        override fun configureRequest(builder: HttpRequestBuilder, request: LKAIChatRequest) {
            val body = buildJsonObject { put("model", request.model) }
            builder.url("https://fake.invalid/chat")
            builder.setBody(TextContent(text = body.toString(), contentType = ContentType.Application.Json))
        }

        override fun httpError(statusCode: Int, headers: Headers, body: String): LKAIException? {
            if (statusCode != 400) return null
            return try {
                val message = LKAIJsonObjectReader.parse(body, path = "body").requiredString("message")
                LKAIException.InvalidRequest(developerMessage = message)
            } catch (_: LKAIJsonFormatException) {
                null
            }
        }

        override fun makeEventMapper(): LKAIServerSentEventMapping = FakeEventMapper()
    }

    /** 每則事件的意思都寫在自己的資料裡，不需要記錄前面的事件。 */
    private class FakeEventMapper : LKAIServerSentEventMapping {

        override fun handle(event: LKAIServerSentEvent): List<LKAIChatStreamEvent> {
            val data = LKAIJsonObjectReader.parse(event.data, path = "event")
            return when (val type = data.requiredString("type")) {
                "text" -> listOf(LKAIChatStreamEvent.TextDelta(data.requiredString("text")))
                "finish" -> listOf(LKAIChatStreamEvent.Finished(makeCompletion(data)))
                "refusal" -> throw LKAIException.Refused(detail = data.optionalString("detail"))
                "invalidRequest" -> throw LKAIException.InvalidRequest(developerMessage = data.optionalString("message"))
                "error" -> throw LKAIUnrecognizedStreamError.from(
                    code = data.optionalString("code"),
                    message = data.optionalString("message"),
                )
                else -> error("假供應商沒有這種事件：$type")
            }
        }

        private fun makeCompletion(data: LKAIJsonObjectReader): LKAIChatCompletion = LKAIChatCompletion(
            finishReason = LKAIFinishReason.valueOf(data.requiredString("reason")),
            usage = data.optionalObject("usage")?.let { usage ->
                LKAIUsage(
                    inputTokens = checkNotNull(usage.optionalInt("input")),
                    outputTokens = checkNotNull(usage.optionalInt("output")),
                    cachedInputTokens = usage.optionalInt("cached"),
                    reasoningOutputTokens = usage.optionalInt("reasoning"),
                )
            },
            respondingModel = data.optionalString("model"),
        )
    }
}

/** [LKAIFakeChatClient] 認得的事件。 */
internal object LKAIFakeEvents {

    /** 一段文字。 */
    fun text(text: String): LKAIServerSentEvent = event("text") { put("text", text) }

    /** 回答結束；[usage] 與 [model] 為 `null` 時事件沒有那個欄位。 */
    fun finish(
        reason: LKAIFinishReason = LKAIFinishReason.COMPLETED,
        usage: LKAIUsage? = null,
        model: String? = null,
    ): LKAIServerSentEvent = event("finish") {
        put("reason", reason.name)
        usage?.let { usage ->
            putJsonObject("usage") {
                put("input", usage.inputTokens)
                put("output", usage.outputTokens)
                usage.cachedInputTokens?.let { put("cached", it) }
                usage.reasoningOutputTokens?.let { put("reasoning", it) }
            }
        }
        model?.let { put("model", it) }
    }

    /** 模型拒絕回答；[detail] 為 `null` 時事件沒有那個欄位。 */
    fun refusal(detail: String? = null): LKAIServerSentEvent = event("refusal") {
        detail?.let { put("detail", it) }
    }

    /** 服務說請求有問題；[message] 為 `null` 時事件沒有那個欄位。 */
    fun invalidRequest(message: String?): LKAIServerSentEvent = event("invalidRequest") {
        message?.let { put("message", it) }
    }

    /** 沒有任何規則認得的錯誤；[code] 與 [message] 為 `null` 時事件沒有那個欄位。 */
    fun error(code: String?, message: String?): LKAIServerSentEvent = event("error") {
        code?.let { put("code", it) }
        message?.let { put("message", it) }
    }

    /** 依序交出 [texts] 之後以 `COMPLETED` 結束的完整串流。 */
    fun completeStream(vararg texts: String): List<LKAIServerSentEvent> = texts.map(::text) + finish()

    private fun event(
        type: String,
        fields: JsonObjectBuilder.() -> Unit = {},
    ): LKAIServerSentEvent {
        val data = buildJsonObject {
            put("type", type)
            fields()
        }
        return LKAIServerSentEvent(event = "message", data = data.toString())
    }
}
