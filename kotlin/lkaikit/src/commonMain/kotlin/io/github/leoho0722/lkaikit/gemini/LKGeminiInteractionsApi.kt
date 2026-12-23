package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIApiKey
import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIEffort
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIMessageRole
import io.github.leoho0722.lkaikit.LKAIServerSentEventChatStreaming
import io.github.leoho0722.lkaikit.LKAIServerSentEventMapping
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.request.HttpRequestBuilder
import io.ktor.client.request.setBody
import io.ktor.client.request.url
import io.ktor.http.ContentType
import io.ktor.http.Headers
import io.ktor.http.content.TextContent
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.addJsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray
import kotlinx.serialization.json.putJsonObject

/**
 * [LKGeminiClient] 背後的 Interactions API 呼叫：組出請求、分類錯誤回應、建立事件對應狀態。
 *
 * 獨立成 internal 類別，因為公開的 [LKGeminiClient] 不能實作 internal 的 [LKAIServerSentEventChatStreaming]。
 * 金鑰只在 [configureRequest] 經過 [LKAIApiKey.headerValue] 的檢查放進 `x-goog-api-key` 標頭；
 * 檢查不過時丟出的 [LKAIException.InvalidApiKey] 在 engine 收到請求之前發生。
 */
internal class LKGeminiInteractionsApi(
    override val apiKey: LKAIApiKey,
    override val engine: HttpClientEngine,
    private val shouldStoreResponses: Boolean,
) : LKAIServerSentEventChatStreaming {

    override fun configureRequest(builder: HttpRequestBuilder, request: LKAIChatRequest) {
        builder.url(ENDPOINT)
        builder.headers.append("x-goog-api-key", apiKey.headerValue())
        val body = makeRequestBody(request, shouldStoreResponses)
        builder.setBody(TextContent(text = body.toString(), contentType = ContentType.Application.Json))
    }

    /** 先試 Interactions 格式，不是的話再試 Google 通用格式。 */
    override fun httpError(statusCode: Int, headers: Headers, body: String): LKAIException? {
        val interactionsBody = LKGeminiErrorBody.parse(body)
            ?: return LKGeminiGoogleErrorBody.parse(body)?.httpException(statusCode)
        return interactionsBody.httpException(statusCode)
    }

    override fun makeEventMapper(): LKAIServerSentEventMapping = LKGeminiStreamState()

    override fun toString(): String = "LKGeminiInteractionsApi()"

    private companion object {

        /** Interactions API `v1` 的端點，沒有查詢字串。 */
        const val ENDPOINT = "https://generativelanguage.googleapis.com/v1/interactions"

        /**
         * 組出請求內容：模型、系統指示（有的時候）、每則訊息一個步驟、生成設定、固定串流與保存設定。
         * 生成設定只放輸出上限與 effort（有的時候），不放取樣參數與 `thinking_budget`，
         * 與 Swift 版的 `LKGeminiInteractionsRequestBody` 相同。
         */
        fun makeRequestBody(request: LKAIChatRequest, shouldStoreResponses: Boolean): JsonObject = buildJsonObject {
            put("model", request.model)
            request.systemPrompt?.let { put("system_instruction", it) }
            putJsonArray("input") {
                for (message in request.messages) {
                    addJsonObject {
                        put("type", message.role.geminiStepType)
                        putJsonArray("content") {
                            addJsonObject {
                                put("type", "text")
                                put("text", message.text)
                            }
                        }
                    }
                }
            }
            putJsonObject("generation_config") {
                put("max_output_tokens", request.maxOutputTokens)
                request.effort?.let { put("thinking_level", it.geminiName) }
            }
            put("stream", true)
            put("store", shouldStoreResponses)
        }

        /** 訊息的角色對應的步驟類型；Interactions API 以步驟表示對話，沒有角色欄位。 */
        val LKAIMessageRole.geminiStepType: String
            get() = when (this) {
                LKAIMessageRole.USER -> "user_input"
                LKAIMessageRole.ASSISTANT -> "model_output"
            }

        val LKAIEffort.geminiName: String
            get() = when (this) {
                LKAIEffort.NO_REASONING -> "none"
                LKAIEffort.MINIMAL -> "minimal"
                LKAIEffort.LOW -> "low"
                LKAIEffort.MEDIUM -> "medium"
                LKAIEffort.HIGH -> "high"
                LKAIEffort.XHIGH -> "xhigh"
                LKAIEffort.MAX -> "max"
            }
    }
}
