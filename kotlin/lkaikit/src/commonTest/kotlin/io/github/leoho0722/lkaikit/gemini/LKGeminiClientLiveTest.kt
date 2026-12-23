package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIEffort
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIMessage
import io.github.leoho0722.lkaikit.LKAIMessageRole
import io.github.leoho0722.lkaikit.liveTestApiKey
import io.github.leoho0722.lkaikit.liveTestEngine
import io.github.leoho0722.lkaikit.skipLiveTest
import io.ktor.client.engine.HttpClientEngine
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.seconds

/**
 * 呼叫實際 Gemini API 的測試，會產生費用。
 *
 * 只在測試程序有環境變數 `LKAI_GEMINI_API_KEY` 時呼叫；iOS 模擬器的測試程序要由呼叫端設定
 * `SIMCTL_CHILD_LKAI_GEMINI_API_KEY` 才讀得到。沒有金鑰時，JVM 與 Android host 顯示為略過，
 * iOS 直接結束、不呼叫 API。金鑰不放進任何輸出或斷言訊息。
 */
class LKGeminiClientLiveTest {

    // spectra-scenario: kotlin-library / Run the checks without an API key
    @Test
    fun stream_要求只回一個詞_以完成結束且有文字與用量與回應的模型() = liveTest { apiKey, engine ->
        assertCompletes(LKGeminiClient(apiKey = apiKey, engine = engine), effort = null)
    }

    // spectra-scenario: kotlin-library / Run the checks without an API key
    @Test
    fun stream_effort為LOW_以完成結束且有文字與用量與回應的模型() = liveTest { apiKey, engine ->
        assertCompletes(LKGeminiClient(apiKey = apiKey, engine = engine), effort = LKAIEffort.LOW)
    }

    // spectra-scenario: kotlin-library / Run the checks without an API key
    @Test
    fun stream_錯誤的金鑰_丟出InvalidApiKey() = liveTest { _, engine ->
        assertFailsWith<LKAIException.InvalidApiKey> {
            LKGeminiClient(apiKey = "invalid-key", engine = engine).stream(makeRequest(effort = null)).collect()
        }
        println("live test ran: invalid key rejected")
    }

    private suspend fun assertCompletes(client: LKGeminiClient, effort: LKAIEffort?) {
        val events = client.stream(makeRequest(effort)).toList()

        val text = events.filterIsInstance<LKAIChatStreamEvent.TextDelta>().joinToString(separator = "") { it.text }
        val completion = assertIs<LKAIChatStreamEvent.Finished>(events.last()).completion
        assertEquals(LKAIFinishReason.COMPLETED, completion.finishReason)
        assertTrue(text.isNotBlank(), "回答的文字是空的")
        assertNotNull(completion.usage)
        assertTrue(!completion.respondingModel.isNullOrEmpty(), "沒有回應的模型")
        println("live test ran: ${completion.respondingModel}, effort $effort, text length ${text.length}, ${completion.usage}")
    }

    private fun makeRequest(effort: LKAIEffort?): LKAIChatRequest = LKAIChatRequest(
        model = "gemini-3.5-flash-lite",
        messages = listOf(LKAIMessage(role = LKAIMessageRole.USER, text = "Reply with the single word OK.")),
        maxOutputTokens = 1024,
        effort = effort,
    )

    /** 有金鑰時以平台的 engine 執行 [block]，結束後關閉 engine；沒有時略過。 */
    private fun liveTest(block: suspend (apiKey: String, engine: HttpClientEngine) -> Unit) {
        val apiKey = liveTestApiKey("LKAI_GEMINI_API_KEY") ?: return skipLiveTest("LKAI_GEMINI_API_KEY is not set")
        runTest(timeout = 60.seconds) {
            liveTestEngine().use { engine -> block(apiKey, engine) }
        }
    }
}
