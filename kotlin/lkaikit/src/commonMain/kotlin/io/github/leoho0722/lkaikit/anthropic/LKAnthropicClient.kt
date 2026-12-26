package io.github.leoho0722.lkaikit.anthropic

import io.github.leoho0722.lkaikit.LKAIApiKey
import io.github.leoho0722.lkaikit.LKAIChatClient
import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.makeStream
import io.ktor.client.engine.HttpClientEngine
import kotlinx.coroutines.flow.Flow

/**
 * 呼叫 Anthropic Messages API 的對話 client，一律以串流取得回答。
 *
 * 端點固定是 `https://api.anthropic.com/v1/messages`，`anthropic-version` 固定是 `2026-10-21`，與 Swift 版相同；
 * 憑證是 API 金鑰或 access token：以建構子建立時放在 `x-api-key` 標頭，以 [withAccessToken] 建立時放在
 * `Authorization: Bearer`，種類不從內容判斷。憑證不出現在網址、[toString] 或錯誤訊息。不跟隨轉址：回應 3xx 時以
 * [io.github.leoho0722.lkaikit.LKAIException.InvalidResponse] 失敗。
 *
 * 每次收集以傳入的 engine 建立一個 Ktor `HttpClient`，收集結束時關閉 client，不關閉 engine；
 * engine 由 App 建立、共用與關閉，例如 Android 用 `OkHttp.create { config { readTimeout(60, TimeUnit.SECONDS) } }`、
 * iOS 用 `Darwin.create()`。
 * 逾時、log 與重送照 engine 的設定，這個 client 不另外設定；OkHttp engine 預設的讀取逾時只有 10 秒，
 * 模型思考較久、串流停頓超過時以 [io.github.leoho0722.lkaikit.LKAIException.Transport] 失敗，所以要調長。
 */
public class LKAnthropicClient private constructor(private val messagesApi: LKAnthropicMessagesApi) : LKAIChatClient {

    /**
     * 以 API 金鑰建立 client。
     *
     * @param apiKey Anthropic 的 API 金鑰；client 只保存在記憶體，不寫到任何地方。每個字元都要是可見的 ASCII
     *   （U+0021 到 U+007E），否則收集時丟出沒有 `cause` 的 [io.github.leoho0722.lkaikit.LKAIException.InvalidApiKey]，不送出請求。
     * @param engine 送出請求的 Ktor engine。
     */
    public constructor(apiKey: String, engine: HttpClientEngine) : this(
        LKAnthropicMessagesApi(
            apiKey = LKAIApiKey(apiKey),
            engine = engine,
            credentialKind = LKAnthropicCredentialKind.API_KEY,
        ),
    )

    override fun stream(request: LKAIChatRequest): Flow<LKAIChatStreamEvent> = messagesApi.makeStream(request)

    /** 固定是 `LKAnthropicClient()`，不含憑證與 engine。 */
    override fun toString(): String = "LKAnthropicClient()"

    public companion object {

        /**
         * 以 access token 建立 client，用於以 Workload Identity Federation 換到的短效 token。
         *
         * 不換新 token，也不檢查到期時間：過期前由 App 換新並重新建立 client。服務不接受它（例如過期或被撤銷）時，
         * 和 API 金鑰無效一樣是 [io.github.leoho0722.lkaikit.LKAIException.InvalidApiKey]。
         *
         * @param accessToken App 取得的 Anthropic access token；保存方式與字元的限制和 API 金鑰相同。
         * @param engine 送出請求的 Ktor engine。
         * @return 以 `Authorization: Bearer` 送出請求的 client。
         */
        public fun withAccessToken(accessToken: String, engine: HttpClientEngine): LKAnthropicClient =
            LKAnthropicClient(
                LKAnthropicMessagesApi(
                    apiKey = LKAIApiKey(accessToken),
                    engine = engine,
                    credentialKind = LKAnthropicCredentialKind.ACCESS_TOKEN,
                ),
            )
    }
}
