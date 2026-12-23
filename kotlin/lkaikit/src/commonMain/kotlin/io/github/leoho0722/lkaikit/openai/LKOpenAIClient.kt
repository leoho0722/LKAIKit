package io.github.leoho0722.lkaikit.openai

import io.github.leoho0722.lkaikit.LKAIApiKey
import io.github.leoho0722.lkaikit.LKAIChatClient
import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.makeStream
import io.ktor.client.engine.HttpClientEngine
import kotlinx.coroutines.flow.Flow

/**
 * 呼叫 OpenAI Responses API 的對話 client，一律以串流取得回答。
 *
 * 端點固定是 `https://api.openai.com/v1/responses`，與 Swift 版相同；金鑰只放在 `Authorization` 標頭，不出現在網址、
 * [toString] 或錯誤訊息。不跟隨轉址：回應 3xx 時以 [io.github.leoho0722.lkaikit.LKAIException.InvalidResponse] 失敗。
 *
 * 模型拒答時丟出的 [io.github.leoho0722.lkaikit.LKAIException.Refused]，`detail` 可能是模型寫的拒答文字，
 * 可能引用使用者的內容，寫進 log 之前要留意。
 *
 * 每次收集以 [engine] 建立一個 Ktor `HttpClient`，收集結束時關閉 client，不關閉 [engine]；
 * [engine] 由 App 建立、共用與關閉，例如 Android 用 `OkHttp.create { config { readTimeout(60, TimeUnit.SECONDS) } }`、
 * iOS 用 `Darwin.create()`。
 * 逾時、log 與重送照 [engine] 的設定，這個 client 不另外設定；OkHttp engine 預設的讀取逾時只有 10 秒，
 * 模型思考較久、串流停頓超過時以 [io.github.leoho0722.lkaikit.LKAIException.Transport] 失敗，所以要調長。
 *
 * @param apiKey OpenAI 的 API 金鑰；client 只保存在記憶體，不寫到任何地方。每個字元都要是可見的 ASCII
 *   （U+0021 到 U+007E），否則收集時丟出沒有 `cause` 的 [io.github.leoho0722.lkaikit.LKAIException.InvalidApiKey]，不送出請求。
 * @param engine 送出請求的 Ktor engine。
 * @param shouldStoreResponses 是否讓 OpenAI 保存回應，每次請求都以 `store` 送出；預設不保存。
 */
public class LKOpenAIClient(
    apiKey: String,
    engine: HttpClientEngine,
    private val shouldStoreResponses: Boolean = false,
) : LKAIChatClient {

    private val responsesApi = LKOpenAIResponsesApi(
        apiKey = LKAIApiKey(apiKey),
        engine = engine,
        shouldStoreResponses = shouldStoreResponses,
    )

    override fun stream(request: LKAIChatRequest): Flow<LKAIChatStreamEvent> = responsesApi.makeStream(request)

    /** 只有型別名稱與保存設定，不含金鑰與 engine。 */
    override fun toString(): String = "LKOpenAIClient(shouldStoreResponses=$shouldStoreResponses)"
}
