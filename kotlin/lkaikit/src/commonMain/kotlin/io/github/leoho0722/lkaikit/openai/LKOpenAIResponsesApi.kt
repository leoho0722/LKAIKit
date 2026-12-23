package io.github.leoho0722.lkaikit.openai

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
import io.ktor.http.HttpHeaders
import io.ktor.http.content.TextContent
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.addJsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray
import kotlinx.serialization.json.putJsonObject

/**
 * [LKOpenAIClient] 背後的 Responses API 呼叫：組出請求、分類錯誤回應、建立事件對應狀態。
 *
 * 獨立成 internal 類別，因為公開的 [LKOpenAIClient] 不能實作 internal 的 [LKAIServerSentEventChatStreaming]。
 * 金鑰只在 [configureRequest] 經過 [LKAIApiKey.headerValue] 的檢查放進 `Authorization` 標頭；
 * 檢查不過時丟出的 [LKAIException.InvalidApiKey] 在 engine 收到請求之前發生。
 */
internal class LKOpenAIResponsesApi(
    override val apiKey: LKAIApiKey,
    override val engine: HttpClientEngine,
    private val shouldStoreResponses: Boolean,
) : LKAIServerSentEventChatStreaming {

    override fun configureRequest(builder: HttpRequestBuilder, request: LKAIChatRequest) {
        builder.url(ENDPOINT)
        builder.headers.append(HttpHeaders.Authorization, "Bearer ${apiKey.headerValue()}")
        val body = makeRequestBody(request, shouldStoreResponses)
        builder.setBody(TextContent(text = body.toString(), contentType = ContentType.Application.Json))
    }

    override fun httpError(statusCode: Int, headers: Headers, body: String): LKAIException? =
        LKOpenAIErrorBody.parse(body)?.httpException(statusCode)

    override fun makeEventMapper(): LKAIServerSentEventMapping = LKOpenAIStreamState()

    override fun toString(): String = "LKOpenAIResponsesApi()"

    private companion object {

        /** Responses API 的端點，沒有查詢字串。 */
        const val ENDPOINT = "https://api.openai.com/v1/responses"

        /**
         * 組出請求內容：模型、系統指示（有的時候）、訊息、輸出上限、固定串流、保存設定，以及 effort（有的時候）。
         * 不放 `temperature` 與 `top_p`，與 Swift 版的 `LKOpenAIResponsesRequestBody` 相同。
         * 輸出上限照原值送出：API 寫明最少是 16，低於它時由服務拒絕，這裡不調整。
         */
        fun makeRequestBody(request: LKAIChatRequest, shouldStoreResponses: Boolean): JsonObject = buildJsonObject {
            put("model", request.model)
            request.systemPrompt?.let { put("instructions", it) }
            putJsonArray("input") {
                for (message in request.messages) {
                    addJsonObject {
                        put("role", message.role.openAIName)
                        put("content", message.text)
                    }
                }
            }
            put("max_output_tokens", request.maxOutputTokens)
            put("stream", true)
            put("store", shouldStoreResponses)
            request.effort?.let { effort ->
                putJsonObject("reasoning") {
                    put("effort", effort.openAIName)
                }
            }
        }

        val LKAIMessageRole.openAIName: String
            get() = when (this) {
                LKAIMessageRole.USER -> "user"
                LKAIMessageRole.ASSISTANT -> "assistant"
            }

        val LKAIEffort.openAIName: String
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
