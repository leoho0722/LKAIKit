package io.github.leoho0722.lkaikit.anthropic

import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIMessage
import io.github.leoho0722.lkaikit.LKAIMessageRole
import io.github.leoho0722.lkaikit.liveTestApiKey
import io.github.leoho0722.lkaikit.liveTestEngine
import io.github.leoho0722.lkaikit.skipLiveTest
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.seconds

/**
 * 呼叫實際 Anthropic API 的測試，會產生費用。
 *
 * 只在測試程序有環境變數 `LKAI_ANTHROPIC_API_KEY` 時呼叫；iOS 模擬器的測試程序要由呼叫端設定
 * `SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY` 才讀得到。沒有金鑰時，JVM 與 Android host 顯示為略過，
 * iOS 直接結束、不呼叫 API。金鑰不放進任何輸出或斷言訊息。
 */
class LKAnthropicClientLiveTest {

    // spectra-scenario: kotlin-library / Run the checks without an API key
    @Test
    fun stream_要求只回一個詞_以完成結束且文字不為空() {
        val apiKey = liveTestApiKey("LKAI_ANTHROPIC_API_KEY") ?: return skipLiveTest("LKAI_ANTHROPIC_API_KEY is not set")
        val request = LKAIChatRequest(
            model = "claude-haiku-5-5",
            messages = listOf(LKAIMessage(role = LKAIMessageRole.USER, text = "Reply with the single word OK.")),
            maxOutputTokens = 1024,
        )

        runTest(timeout = 60.seconds) {
            liveTestEngine().use { engine ->
                val events = LKAnthropicClient(apiKey = apiKey, engine = engine).stream(request).toList()

                val text = events.filterIsInstance<LKAIChatStreamEvent.TextDelta>().joinToString(separator = "") { it.text }
                val finished = assertIs<LKAIChatStreamEvent.Finished>(events.last())
                assertEquals(LKAIFinishReason.COMPLETED, finished.completion.finishReason)
                assertTrue(text.isNotBlank(), "回答的文字是空的")
                println("live test ran: text length ${text.length}")
            }
        }
    }
}
