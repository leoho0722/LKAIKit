package io.github.leoho0722.lkaikit

import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockRequestHandleScope
import io.ktor.client.engine.mock.respond
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.content.TextContent
import io.ktor.http.headersOf
import io.ktor.utils.io.ByteReadChannel
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement

/**
 * 先記錄每個收到的請求，再交給 handler 回應的 MockEngine。
 *
 * MockEngine 自己的 `requestHistory` 只記錄 handler 成功回應的請求，handler 丟出例外或被取消時不會記錄，
 * 所以測試以這裡的 [requests] 計算收到幾個請求。
 */
internal class LKAIRecordingEngine(
    handler: suspend MockRequestHandleScope.(HttpRequestData) -> HttpResponseData,
) {

    private val recorded = mutableListOf<HttpRequestData>()

    /** 依序收到的請求。 */
    val requests: List<HttpRequestData> get() = recorded.toList()

    /** 交給 client 的 engine。 */
    val engine: MockEngine = MockEngine { request ->
        recorded += request
        handler(request)
    }
}

/** 共用的合法請求：模型、一則使用者訊息與輸出上限，沒有系統指示，與 Swift 版的 `validRequest` 相同。 */
internal val validRequest = LKAIChatRequest(
    model = "claude-opus-5-5",
    messages = listOf(LKAIMessage(role = LKAIMessageRole.USER, text = "Hi")),
    maxOutputTokens = 1024,
)

/** 事件串流的回應標頭。 */
internal val serverSentEventHeaders = headersOf(HttpHeaders.ContentType, "text/event-stream")

/** 把 SSE 事件組成回應內容：每個事件是 `event:` 與 `data:` 兩行加一個空行，行尾用 [lineEnding]。 */
internal fun serverSentEventBody(events: List<LKAIServerSentEvent>, lineEnding: String = "\n"): String =
    events.joinToString(separator = "") { event ->
        "event: ${event.event}$lineEnding" + "data: ${event.data}$lineEnding" + lineEnding
    }

/** 以狀態 200 與事件串流回應。 */
internal fun MockRequestHandleScope.respondEvents(events: List<LKAIServerSentEvent>): HttpResponseData =
    respond(serverSentEventBody(events), HttpStatusCode.OK, serverSentEventHeaders)

/** 以指定的狀態碼、標頭與內容回應，內容預設是解析不了的 `not json`。 */
internal fun MockRequestHandleScope.respondStatus(
    status: Int,
    body: String = "not json",
    headers: Map<String, String> = emptyMap(),
): HttpResponseData = respond(
    ByteReadChannel(body.encodeToByteArray()),
    HttpStatusCode.fromValue(status),
    headersOf(*headers.map { (name, value) -> name to listOf(value) }.toTypedArray()),
)

/** 請求內容的文字；client 一律以 `TextContent` 送出 JSON。 */
internal val HttpRequestData.bodyText: String get() = (body as TextContent).text

/** 請求內容解析成的 JSON。 */
internal val HttpRequestData.bodyJson: JsonElement get() = Json.parseToJsonElement(bodyText)

/** 把錯誤寫成「種類(欄位=值)」的文字，方便以範例表比對；沒有欄位的種類只寫名稱。 */
internal fun LKAIException.describe(): String = when (this) {
    is LKAIException.RateLimited -> "RateLimited(retryAfter=$retryAfter)"
    is LKAIException.ServiceUnavailable -> "ServiceUnavailable(statusCode=$statusCode, retryAfter=$retryAfter)"
    is LKAIException.InvalidRequest -> "InvalidRequest(developerMessage=$developerMessage)"
    is LKAIException.Refused -> "Refused(detail=$detail)"
    is LKAIException.InvalidResponse -> "InvalidResponse(reason=$reason)"
    else -> this::class.simpleName.orEmpty()
}

/**
 * 收集一條串流的結果。
 *
 * @param texts 依序收到的文字，每個 `TextDelta` 一個。
 * @param end 串流怎麼結束：`Finished(<結束原因>)`，或 [describe] 寫成的錯誤；
 *   事件格式錯誤時一律是 `Malformed`，因為 spec 只規定 `reason` 的開頭。
 */
internal data class LKAIStreamOutcome(val texts: List<String>, val end: String)

/** 收集 [request] 的串流到結束或失敗，回傳寫成文字的結果，方便以範例表比對。 */
internal suspend fun LKAIChatClient.collectOutcome(request: LKAIChatRequest = validRequest): LKAIStreamOutcome {
    val texts = mutableListOf<String>()
    var end = "no finish event"
    try {
        stream(request).collect { event ->
            when (event) {
                is LKAIChatStreamEvent.TextDelta -> texts += event.text
                is LKAIChatStreamEvent.Finished -> end = "Finished(${event.completion.finishReason})"
            }
        }
    } catch (error: LKAIException) {
        val isMalformed = error is LKAIException.InvalidResponse && error.reason.startsWith("Malformed stream event")
        end = if (isMalformed) "Malformed" else error.describe()
    }
    return LKAIStreamOutcome(texts, end)
}
