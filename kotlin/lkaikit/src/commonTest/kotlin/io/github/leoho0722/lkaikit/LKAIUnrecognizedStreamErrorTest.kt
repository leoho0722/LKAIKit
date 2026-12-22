package io.github.leoho0722.lkaikit

import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import io.github.leoho0722.lkaikit.anthropic.LKAnthropicTestEvents
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class LKAIUnrecognizedStreamErrorTest {

    // spectra-scenario: kotlin-chat-client / Map stream errors that no rule recognizes
    // spectra-scenario: kotlin-chat-client / Map stream errors that no rule recognizes / unrecognized error objects
    @Test
    fun stream_交出文字後收到對應不到的error事件_先交出文字再依有沒有錯誤代碼失敗() = runTest {
        // error 物件與預期的錯誤
        val cases = listOf(
            """{"type":"brand_new_error","message":"Something new"}""" to
                "InvalidResponse(reason=Unrecognized stream error code brand_new_error: Something new)",
            """{"type":"brand_new_error"}""" to "InvalidResponse(reason=Unrecognized stream error code brand_new_error: no message)",
            """{"message":"Something"}""" to "ServiceUnavailable(statusCode=500, retryAfter=null)",
        )

        for ((errorObject, expected) in cases) {
            val events = with(LKAnthropicTestEvents) {
                listOf(
                    messageStart(),
                    textBlockStart(),
                    textDelta("Hi"),
                    LKAIServerSentEvent(event = "error", data = """{"type":"error","error":$errorObject}"""),
                )
            }
            val recording = LKAIRecordingEngine { respondEvents(events) }
            val received = mutableListOf<LKAIChatStreamEvent>()

            val error = assertFailsWith<LKAIException> {
                LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(validRequest).collect { received += it }
            }

            assertEquals(listOf<LKAIChatStreamEvent>(LKAIChatStreamEvent.TextDelta("Hi")), received, errorObject)
            assertEquals(expected, error.describe(), errorObject)
        }
    }
}
