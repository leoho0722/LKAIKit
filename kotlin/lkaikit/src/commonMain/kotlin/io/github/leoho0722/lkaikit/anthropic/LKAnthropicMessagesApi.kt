package io.github.leoho0722.lkaikit.anthropic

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
 * [LKAnthropicClient] 背後的 Messages API 呼叫：組出請求、分類錯誤回應、建立事件對應狀態。
 *
 * 獨立成 internal 類別，因為公開的 [LKAnthropicClient] 不能實作 internal 的 [LKAIServerSentEventChatStreaming]。
 * 憑證只在 [configureRequest] 經過 [LKAIApiKey.headerValue] 的檢查放進 [credentialKind] 對應的標頭；
 * 檢查不過時丟出的 [LKAIException.InvalidApiKey] 在 engine 收到請求之前發生。
 *
 * @param credentialKind [apiKey] 放的是哪一種憑證，由建立 client 的方式決定。
 */
internal class LKAnthropicMessagesApi(
    override val apiKey: LKAIApiKey,
    override val engine: HttpClientEngine,
    private val credentialKind: LKAnthropicCredentialKind,
) : LKAIServerSentEventChatStreaming {

    override fun configureRequest(builder: HttpRequestBuilder, request: LKAIChatRequest) {
        builder.url(ENDPOINT)
        when (credentialKind) {
            LKAnthropicCredentialKind.API_KEY ->
                builder.headers.append("x-api-key", apiKey.headerValue())
            LKAnthropicCredentialKind.ACCESS_TOKEN ->
                builder.headers.append(HttpHeaders.Authorization, "Bearer ${apiKey.headerValue()}")
        }
        builder.headers.append("anthropic-version", API_VERSION)
        builder.setBody(TextContent(text = makeRequestBody(request).toString(), contentType = ContentType.Application.Json))
    }

    override fun httpError(statusCode: Int, headers: Headers, body: String): LKAIException? =
        LKAnthropicErrorBody.parse(body)?.lkaiException(statusCode = statusCode, retryAfter = headers[HttpHeaders.RetryAfter])

    override fun makeEventMapper(): LKAIServerSentEventMapping = LKAnthropicStreamState()

    override fun toString(): String = "LKAnthropicMessagesApi()"

    private companion object {

        /** Messages API 的端點，沒有查詢字串。 */
        const val ENDPOINT = "https://api.anthropic.com/v1/messages"

        /** 固定的 `anthropic-version`，與 Swift 版相同。 */
        const val API_VERSION = "2026-10-21"

        /**
         * 組出請求內容：模型、輸出上限、系統指示（有的時候）、訊息、固定串流，以及 effort（有的時候）。
         * 不放取樣參數、`thinking` 與 `fallbacks`，與 Swift 版的 `LKAnthropicMessagesRequestBody` 相同（沒有拒答備援）。
         */
        fun makeRequestBody(request: LKAIChatRequest): JsonObject = buildJsonObject {
            put("model", request.model)
            put("max_tokens", request.maxOutputTokens)
            request.systemPrompt?.let { put("system", it) }
            putJsonArray("messages") {
                for (message in request.messages) {
                    addJsonObject {
                        put("role", message.role.anthropicName)
                        put("content", message.text)
                    }
                }
            }
            put("stream", true)
            request.effort?.let { effort ->
                putJsonObject("output_config") {
                    put("effort", effort.anthropicName)
                }
            }
        }

        val LKAIMessageRole.anthropicName: String
            get() = when (this) {
                LKAIMessageRole.USER -> "user"
                LKAIMessageRole.ASSISTANT -> "assistant"
            }

        val LKAIEffort.anthropicName: String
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
