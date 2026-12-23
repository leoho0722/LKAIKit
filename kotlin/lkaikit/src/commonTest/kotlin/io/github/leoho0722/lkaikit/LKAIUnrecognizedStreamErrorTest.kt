package io.github.leoho0722.lkaikit

import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class LKAIUnrecognizedStreamErrorTest {

    // spectra-scenario: kotlin-chat-client / Map stream errors that no rule recognizes
    // spectra-scenario: kotlin-chat-client / Map stream errors that no rule recognizes / unrecognized error events
    @Test
    fun stream_交出文字後收到對應不到的error事件_先交出文字再依有沒有錯誤代碼失敗() = runTest {
        // 錯誤代碼、訊息與預期的錯誤
        val cases = listOf(
            Triple(
                "brand_new_error",
                "Something new",
                "InvalidResponse(reason=Unrecognized stream error code brand_new_error: Something new)",
            ),
            Triple("brand_new_error", null, "InvalidResponse(reason=Unrecognized stream error code brand_new_error: no message)"),
            Triple(null, "Something", "ServiceUnavailable(statusCode=500, retryAfter=null)"),
        )

        for ((code, message, expected) in cases) {
            val events = listOf(LKAIFakeEvents.text("Hi"), LKAIFakeEvents.error(code, message))
            val recording = LKAIRecordingEngine { respondEvents(events) }
            val received = mutableListOf<LKAIChatStreamEvent>()

            val error = assertFailsWith<LKAIException> {
                LKAIFakeChatClient(recording.engine).stream(validRequest).collect { received += it }
            }

            assertEquals(listOf<LKAIChatStreamEvent>(LKAIChatStreamEvent.TextDelta("Hi")), received, "$code / $message")
            assertEquals(expected, error.describe(), "$code / $message")
        }
    }
}
