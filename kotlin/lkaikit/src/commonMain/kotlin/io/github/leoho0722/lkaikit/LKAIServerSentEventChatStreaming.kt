package io.github.leoho0722.lkaikit

import io.ktor.client.HttpClient
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.request.HttpRequestBuilder
import io.ktor.client.request.preparePost
import io.ktor.client.statement.HttpResponse
import io.ktor.client.statement.bodyAsChannel
import io.ktor.http.Headers
import io.ktor.http.HttpHeaders
import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.readAvailable
import io.ktor.utils.io.readBuffer
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.SendChannel
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.channelFlow
import kotlinx.io.IOException
import kotlinx.io.readByteArray

/**
 * 以 SSE（Server-Sent Events）串流回答的供應商共用的流程，移植自 Swift 版的 `LKAIServerSentEventChatStreaming`。
 *
 * 供應商只提供下面五項，請求檢查、送出、錯誤分類、SSE 解析與例外分類都在 [makeStream]。
 */
internal interface LKAIServerSentEventChatStreaming {

    /** App 傳入的 engine；每次收集以它建立一個 `HttpClient`，用完關閉 client，不關閉 engine。 */
    val engine: HttpClientEngine

    /** 建立 client 時傳入的憑證，API 金鑰或 access token；共同流程只用它遮蔽錯誤文字。 */
    val apiKey: LKAIApiKey

    /**
     * 設定要送出的請求：網址、標頭與內容。方法固定是 POST。
     *
     * @param builder 要設定的請求。
     * @param request 已檢查過的對話請求。
     */
    fun configureRequest(builder: HttpRequestBuilder, request: LKAIChatRequest)

    /**
     * 依供應商的錯誤格式分類非 2xx 的回應。
     *
     * @param statusCode 回應的 HTTP 狀態碼。
     * @param headers 回應標頭。
     * @param body 錯誤內容，最多 65,536 個位元組解碼成的文字。
     * @return 對應的錯誤；認不得時為 `null`，由共同流程改用 [LKAIDefaultHttpError]。
     */
    fun httpError(statusCode: Int, headers: Headers, body: String): LKAIException?

    /** 建立一份新的事件對應狀態，每次收集各用一份。 */
    fun makeEventMapper(): LKAIServerSentEventMapping
}

/**
 * 依序檢查請求、送出、處理錯誤回應，再把回應的 SSE 事件對應成對話事件交出。
 *
 * 回傳冷的 [Flow]，每次收集送出一次請求。交出 [LKAIChatStreamEvent.Finished] 後立即結束並停止讀取；
 * 讀完都沒有結束事件時丟出 [LKAIException.InvalidResponse]。
 *
 * 以 `channelFlow` 交出事件：Ktor 的 `execute` 區塊在 iOS（Ktor 4.0 起所有平台）切換到 engine 的 dispatcher，
 * `flow {}` 不允許從其他 coroutine 交出事件。容量 0 讓收集端收下一個事件後才繼續讀取。
 * 收集端丟出的例外發生在收集端自己的 coroutine，不經過這裡的分類，原樣傳到呼叫端；
 * 這裡只會看到收集端失敗造成的取消。
 *
 * 失敗時以錯誤關閉通道、正常結束，不從區塊丟出：區塊丟出的例外會立即取消收集端，
 * 收集端已經從通道拿到、還沒交給呼叫端的事件會被丟掉。收集端取消時照常丟出 `CancellationException`；
 * 只攔 `Exception`，`Error`（例如 `OutOfMemoryError`）原樣傳遞。
 *
 * 交出錯誤前先把文字中的金鑰換成 `[REDACTED]`；回答的文字不改。
 *
 * @param request 要送出的對話請求。
 * @return 依序交出事件的冷 [Flow]。
 */
internal fun LKAIServerSentEventChatStreaming.makeStream(request: LKAIChatRequest): Flow<LKAIChatStreamEvent> =
    channelFlow {
        try {
            request.validate()
            HttpClient(engine) {
                expectSuccess = false
                followRedirects = false
            }.use { client ->
                client.preparePost { configureRequest(this, request) }.execute { response ->
                    val statusCode = response.status.value
                    if (statusCode !in 200..299) {
                        throw makeHttpError(statusCode, response)
                    }
                    relayEvents(response.bodyAsChannel(), makeEventMapper(), this@channelFlow)
                }
            }
        } catch (error: Exception) {
            // 收集端已經取消或失敗時，底層可能丟出其他例外；這時照取消處理，不分類
            ensureActive()
            close(redact(classify(error), apiKey))
        }
    }.buffer(Channel.RENDEZVOUS)

/** 錯誤回應最多讀取的位元組數，與 Swift 版相同。 */
private const val ERROR_BODY_BYTE_LIMIT = 65_536L

/** 每次從回應內容讀取的最大位元組數。 */
private const val READ_CHUNK_SIZE = 8_192

/**
 * 讀出非 2xx 回應的錯誤內容交給供應商分類；供應商認不得時改用狀態碼的預設分類。
 *
 * @throws Throwable 讀取錯誤內容失敗時，丟出通道關閉的原因，由 [classify] 分類。
 */
private suspend fun LKAIServerSentEventChatStreaming.makeHttpError(
    statusCode: Int,
    response: HttpResponse,
): LKAIException {
    val channel = response.bodyAsChannel()
    val bytes = channel.readBuffer(ERROR_BODY_BYTE_LIMIT).readByteArray()
    // 以錯誤關閉的通道讀到的資料不完整，readBuffer 不會丟出關閉的原因，要自己檢查
    channel.closedCause?.let { throw it }
    val body = LKAIUtf8Decoder.decode(bytes)
    return httpError(statusCode, response.headers, body)
        ?: LKAIDefaultHttpError.from(statusCode, response.headers[HttpHeaders.RetryAfter])
}

/**
 * 逐行讀取回應內容，組成 SSE 事件交給 [mapper]，依序把它回傳的對話事件送進 [output]；送出結束事件就停止讀取。
 *
 * @throws LKAIException.InvalidResponse 讀完都沒有結束事件時。
 * @throws Throwable [mapper] 丟出的錯誤原樣丟出；通道以錯誤關閉時丟出關閉的原因。
 */
private suspend fun relayEvents(
    body: ByteReadChannel,
    mapper: LKAIServerSentEventMapping,
    output: SendChannel<LKAIChatStreamEvent>,
) {
    val splitter = LKAIHttpLineSplitter()
    val parser = LKAIServerSentEventParser()
    val chunk = ByteArray(READ_CHUNK_SIZE)

    // 交出這一行組成的事件；交出結束事件時回傳 true
    suspend fun relayLine(line: String): Boolean {
        val serverSentEvent = parser.parse(line) ?: return false
        for (event in mapper.handle(serverSentEvent)) {
            output.send(event)
            if (event is LKAIChatStreamEvent.Finished) {
                return true
            }
        }
        return false
    }

    while (true) {
        val count = body.readAvailable(chunk, 0, chunk.size)
        if (count == -1) {
            break
        }
        for (index in 0 until count) {
            val line = splitter.append(chunk[index]) ?: continue
            if (relayLine(line)) {
                return
            }
        }
    }
    // 以錯誤關閉時 readAvailable 只回傳 -1，不丟出關閉的原因
    body.closedCause?.let { throw it }
    val lastLine = splitter.finish()
    if (lastLine != null && relayLine(lastLine)) {
        return
    }
    parser.finish()
    throw LKAIException.InvalidResponse(reason = "Stream ended before a finish event")
}

/**
 * 分類送出請求與讀取回應時丟出的例外；只在確認收集端沒有取消之後呼叫。
 *
 * [LKAIException] 原樣傳遞；`kotlinx.io.IOException` 與平台的連線失敗是 [LKAIException.Transport]；
 * `CancellationException` 這時不是收集端的取消，而是 engine 自己中止了請求（例如 App 呼叫了 `engine.cancel()`，
 * 或在 engine 關閉之後收集），
 * 也是 [LKAIException.Transport]，和 Swift 版把 task 沒有取消時的 `URLError.cancelled` 當成傳輸錯誤相同；
 * 原樣丟出的話，收集端的 coroutine 會把它當成取消，安靜地結束。
 * 其他例外是 [LKAIException.InvalidResponse]，`cause` 是原本的例外。
 * `Error` 不是 `Exception`，不經過這裡，原樣傳遞。
 */
private fun classify(error: Exception): LKAIException = when {
    error is LKAIException -> error
    error is IOException || error is CancellationException || isPlatformTransportFailure(error) ->
        LKAIException.Transport(cause = error)
    else -> LKAIException.InvalidResponse(reason = "Unexpected error: ${error::class.simpleName}", cause = error)
}

/**
 * 把錯誤帶的服務文字中出現的金鑰換成 `[REDACTED]`。服務可能在錯誤訊息中回顯金鑰，App 常把這些文字寫進 log。
 *
 * [LKAIException] 不是 `sealed`，之後新增帶有服務文字的種類時編譯器不會提醒，要記得加在這裡。
 *
 * @return 種類相同、文字已遮蔽的錯誤；文字不含金鑰時是原本的錯誤，保留它的 stack trace。
 */
private fun redact(error: LKAIException, apiKey: LKAIApiKey): LKAIException {
    val text = when (error) {
        is LKAIException.InvalidRequest -> error.developerMessage
        is LKAIException.Refused -> error.detail
        is LKAIException.InvalidResponse -> error.reason
        else -> null
    } ?: return error
    val redactedText = apiKey.redactIn(text)
    if (redactedText == text) {
        return error
    }
    return when (error) {
        is LKAIException.InvalidRequest -> LKAIException.InvalidRequest(developerMessage = redactedText)
        is LKAIException.Refused -> LKAIException.Refused(detail = redactedText)
        is LKAIException.InvalidResponse -> LKAIException.InvalidResponse(reason = redactedText, cause = error.cause)
        else -> error
    }
}
