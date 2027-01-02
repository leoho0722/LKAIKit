import io.github.leoho0722.lkaikit.LKAIChatClient
import io.github.leoho0722.lkaikit.LKAIChatCompletion
import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIMessage
import io.github.leoho0722.lkaikit.LKAIMessageRole
import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import io.github.leoho0722.lkaikit.gemini.LKGeminiClient
import io.github.leoho0722.lkaikit.openai.LKOpenAIClient
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.engine.okhttp.OkHttp
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import okhttp3.HttpUrl.Companion.toHttpUrl
import java.util.concurrent.TimeUnit

/** 從標準輸入讀到的一個情境；欄位和 Swift 版的使用者程式相同。 */
private class ConsumerCase(
    /** 供應商，值和 `lkaikit` 的子套件名稱相同，例如 `anthropic`。 */
    val provider: String,
    /** 憑證的種類，`apiKey` 或 `accessToken`。 */
    val credential: String,
    /** 明顯是假的憑證。 */
    val key: String,
    /** 模型名稱，同時是情境的名稱。 */
    val model: String,
    /** 呼叫方式：`stream`、`invoke`，或收到第一段文字就取消的 `cancel`。 */
    val operation: String,
)

/** 一個情境交出的結果，以一行 JSON 寫到標準輸出；欄位和 Swift 版的使用者程式相同。 */
private class ConsumerResult(private val case: ConsumerCase) {
    /** 收到的文字，依序接起來。 */
    var text = ""
    /** 收到幾段文字。 */
    var deltas = 0
    /** 結束原因。 */
    var finish: String? = null
    /** 錯誤的種類。 */
    var error: String? = null
    /** 錯誤帶的技術文字。 */
    var detail: String? = null
    /** 供應商要求等待的秒數。 */
    var retryAfter: Long? = null
    /** 錯誤帶的 HTTP 狀態碼。 */
    var status: Int? = null
    /** 原封不動再送一次是否可能成功；沒有錯誤時為 null。 */
    var isRetryable: Boolean? = null
    /** 輸入、輸出、快取與推理的 token 數。 */
    var usage: List<Int?>? = null
    /** 實際回答的模型。 */
    var respondingModel: String? = null
    /** 取消之後等多久才結束，單位為毫秒。 */
    var cancelMilliseconds: Long? = null
    /** 印出 client、錯誤與結果時，是否出現憑證。 */
    var hasLeakedKey = false

    /** 把結束原因與用量寫進結果。 */
    fun record(completion: LKAIChatCompletion) {
        finish = when (completion.finishReason) {
            LKAIFinishReason.COMPLETED -> "completed"
            LKAIFinishReason.MAX_OUTPUT_TOKENS -> "maxOutputTokens"
            LKAIFinishReason.CONTEXT_WINDOW_EXCEEDED -> "contextWindowExceeded"
            else -> "unknown"
        }
        usage = completion.usage?.let {
            listOf(it.inputTokens, it.outputTokens, it.cachedInputTokens, it.reasoningOutputTokens)
        }
        respondingModel = completion.respondingModel
    }

    /** 把錯誤的種類與附帶的資料寫進結果，並檢查印出錯誤時有沒有憑證。 */
    fun record(exception: LKAIException) {
        isRetryable = exception.isRetryable
        when (exception) {
            is LKAIException.InvalidApiKey -> error = "invalidApiKey"
            is LKAIException.PermissionDenied -> error = "permissionDenied"
            is LKAIException.RateLimited -> {
                error = "rateLimited"
                retryAfter = exception.retryAfter?.inWholeSeconds
            }
            is LKAIException.QuotaExceeded -> error = "quotaExceeded"
            is LKAIException.ServiceUnavailable -> {
                error = "serviceUnavailable"
                status = exception.statusCode
                retryAfter = exception.retryAfter?.inWholeSeconds
            }
            is LKAIException.InvalidRequest -> {
                error = "invalidRequest"
                detail = exception.developerMessage
            }
            is LKAIException.Refused -> {
                error = "refused"
                detail = exception.detail
            }
            is LKAIException.Transport -> error = "transport"
            is LKAIException.InvalidResponse -> {
                error = "invalidResponse"
                detail = exception.reason
            }
            else -> error = "unknown"
        }
        hasLeakedKey = hasLeakedKey || case.key in exception.stackTraceToString()
    }

    /** 一行 JSON，寫到標準輸出給檢查腳本讀。 */
    fun toJson(): String {
        val json = buildJsonObject {
            put("provider", case.provider)
            put("credential", case.credential)
            put("model", case.model)
            put("operation", case.operation)
            put("text", text)
            put("deltas", deltas)
            put("finish", finish)
            put("error", error)
            put("detail", detail)
            put("retryAfter", retryAfter)
            put("status", status)
            put("isRetryable", isRetryable)
            usage?.let { counts -> put("usage", buildJsonArray { counts.forEach { add(JsonPrimitive(it)) } }) }
            put("respondingModel", respondingModel)
            put("cancelMilliseconds", cancelMilliseconds)
            put("hasLeakedKey", hasLeakedKey || case.key in listOf(text, detail).joinToString())
        }
        return json.toString()
    }
}

/** 依供應商建立 client；`scenarios.py` 加了供應商而這裡沒有加時，它的每個情境都會失敗。 */
private fun makeClient(case: ConsumerCase, engine: HttpClientEngine): LKAIChatClient? =
    when (case.provider to case.credential) {
        "anthropic" to "apiKey" -> LKAnthropicClient(apiKey = case.key, engine = engine)
        "anthropic" to "accessToken" -> LKAnthropicClient.withAccessToken(accessToken = case.key, engine = engine)
        "openai" to "apiKey" -> LKOpenAIClient(apiKey = case.key, engine = engine)
        "gemini" to "apiKey" -> LKGeminiClient(apiKey = case.key, engine = engine)
        else -> null
    }

/** 建立 OkHttp engine，以 App 也能使用的 interceptor 把送往官方網址的請求改送到本機的替身伺服器。 */
private fun makeEngine(mockAddress: String): HttpClientEngine {
    val mock = mockAddress.toHttpUrl()
    return OkHttp.create {
        config {
            readTimeout(60, TimeUnit.SECONDS)
            addInterceptor { chain ->
                val original = chain.request()
                val url = original.url.newBuilder().scheme(mock.scheme).host(mock.host).port(mock.port).build()
                chain.proceed(
                    original.newBuilder().url(url).header("X-Verify-Original-URL", original.url.toString()).build(),
                )
            }
        }
    }
}

/** 執行一個情境。 */
private suspend fun run(case: ConsumerCase, engine: HttpClientEngine): ConsumerResult {
    val result = ConsumerResult(case)
    val client = makeClient(case, engine)
    if (client == null) {
        result.error = "unsupportedByConsumer"
        return result
    }
    result.hasLeakedKey = case.key in client.toString()
    val request = LKAIChatRequest(
        model = case.model,
        messages = listOf(LKAIMessage(role = LKAIMessageRole.USER, text = "哈囉")),
        systemPrompt = "請以正體中文回答",
        maxOutputTokens = 64,
    )
    val firstDelta = CompletableDeferred<Unit>()
    val collect: suspend () -> Unit = {
        client.stream(request).collect { event ->
            when (event) {
                is LKAIChatStreamEvent.TextDelta -> {
                    result.text += event.text
                    result.deltas += 1
                    firstDelta.complete(Unit)
                }
                is LKAIChatStreamEvent.Finished -> result.record(event.completion)
                else -> result.error = "unknownEvent"
            }
        }
    }
    try {
        when (case.operation) {
            "invoke" -> {
                val response = client.invoke(request)
                result.text = response.text
                result.record(response.completion)
            }
            "cancel" -> coroutineScope {
                val job = async(Dispatchers.Default) {
                    try {
                        collect()
                    } catch (exception: LKAIException) {
                        result.record(exception)
                    } finally {
                        firstDelta.complete(Unit)
                    }
                }
                firstDelta.await()
                val start = System.nanoTime()
                job.cancelAndJoin()
                result.cancelMilliseconds = (System.nanoTime() - start) / 1_000_000
                if (job.isCancelled && result.error == null) {
                    result.error = "cancelled"
                }
            }
            else -> collect()
        }
    } catch (exception: LKAIException) {
        result.record(exception)
    }
    return result
}

fun main() {
    val engine = makeEngine(System.getenv("LKAI_VERIFY_MOCK"))
    runBlocking {
        generateSequence(::readLine).forEach { line ->
            val fields = Json.parseToJsonElement(line).jsonObject
            fun field(name: String) = fields.getValue(name).jsonPrimitive.content
            val case = ConsumerCase(
                field("provider"), field("credential"), field("key"), field("model"), field("operation"),
            )
            println(run(case, engine).toJson())
            System.out.flush()
        }
    }
    engine.close()
}
