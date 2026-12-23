package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIEffort
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIMessage
import io.github.leoho0722.lkaikit.LKAIMessageRole
import io.github.leoho0722.lkaikit.LKAIRecordingEngine
import io.github.leoho0722.lkaikit.bodyJson
import io.github.leoho0722.lkaikit.bodyText
import io.github.leoho0722.lkaikit.respondEvents
import io.github.leoho0722.lkaikit.respondStatus
import io.github.leoho0722.lkaikit.validRequest
import io.ktor.http.HttpMethod
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull

class LKGeminiClientRequestTest {

    private val endpoint = "https://generativelanguage.googleapis.com/v1/interactions"

    // spectra-scenario: kotlin-gemini-provider / Send a request with a system prompt
    @Test
    fun stream_有系統指示的請求_送出符合InteractionsAPI的POST請求() = runTest {
        val recording = recordingEngine()
        val request = LKAIChatRequest(
            model = "gemini-3.5-flash-lite",
            messages = listOf(LKAIMessage(LKAIMessageRole.USER, "Hi")),
            systemPrompt = "Be brief.",
            maxOutputTokens = 1024,
        )

        LKGeminiClient(apiKey = "test-key", engine = recording.engine).stream(request).collect()

        val sent = recording.requests.single()
        assertEquals(HttpMethod.Post, sent.method)
        assertEquals(endpoint, sent.url.toString())
        assertEquals("test-key", sent.headers["x-goog-api-key"])
        assertEquals("application/json", sent.body.contentType.toString())
        assertEquals(
            Json.parseToJsonElement(
                """{"model":"gemini-3.5-flash-lite","system_instruction":"Be brief.",""" +
                    """"input":[{"type":"user_input","content":[{"type":"text","text":"Hi"}]}],""" +
                    """"generation_config":{"max_output_tokens":1024},"stream":true,"store":false}""",
            ),
            sent.bodyJson,
        )
    }

    // spectra-scenario: kotlin-gemini-provider / Omit optional fields
    @Test
    fun stream_沒有系統指示與effort的多則訊息_省略選填欄位並依序送出步驟() = runTest {
        val recording = recordingEngine()
        val request = LKAIChatRequest(
            model = "gemini-3.5-flash-lite",
            messages = listOf(
                LKAIMessage(LKAIMessageRole.USER, "Hi"),
                LKAIMessage(LKAIMessageRole.ASSISTANT, "Hello!"),
                LKAIMessage(LKAIMessageRole.USER, "How are you?"),
            ),
            maxOutputTokens = 1024,
        )

        LKGeminiClient(apiKey = "test-key", engine = recording.engine).stream(request).collect()

        val body = recording.requests.single().bodyJson.jsonObject
        assertFalse("system_instruction" in body)
        assertEquals(Json.parseToJsonElement("""{"max_output_tokens":1024}"""), body["generation_config"])
        assertEquals(
            Json.parseToJsonElement(
                """[{"type":"user_input","content":[{"type":"text","text":"Hi"}]},""" +
                    """{"type":"model_output","content":[{"type":"text","text":"Hello!"}]},""" +
                    """{"type":"user_input","content":[{"type":"text","text":"How are you?"}]}]""",
            ),
            body["input"],
        )
    }

    // spectra-scenario: kotlin-gemini-provider / Send the effort level
    // spectra-scenario: kotlin-gemini-provider / Send the effort level / effort levels
    @Test
    fun stream_各種effort等級_送出對應的thinkingLevel且沒有取樣設定() = runTest {
        val cases = listOf(
            LKAIEffort.NO_REASONING to "none",
            LKAIEffort.MINIMAL to "minimal",
            LKAIEffort.LOW to "low",
            LKAIEffort.MEDIUM to "medium",
            LKAIEffort.HIGH to "high",
            LKAIEffort.XHIGH to "xhigh",
            LKAIEffort.MAX to "max",
        )
        // 範例表涵蓋每個等級
        assertEquals(LKAIEffort.entries.toSet(), cases.map { it.first }.toSet())

        for ((effort, name) in cases) {
            val recording = recordingEngine()
            val request = LKAIChatRequest(
                model = "gemini-3.5-flash-lite",
                messages = validRequest.messages,
                maxOutputTokens = 1024,
                effort = effort,
            )

            LKGeminiClient(apiKey = "test-key", engine = recording.engine).stream(request).collect()

            val body = recording.requests.single().bodyJson.jsonObject
            assertEquals(
                Json.parseToJsonElement("""{"max_output_tokens":1024,"thinking_level":"$name"}"""),
                body["generation_config"],
                effort.name,
            )
            for (key in listOf("temperature", "top_p", "top_k", "thinking_budget")) {
                assertFalse(key in body, "${effort.name} 的內容有 $key")
            }
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Send the storage setting
    // spectra-scenario: kotlin-gemini-provider / Send the storage setting / storage settings
    @Test
    fun stream_各種保存設定_送出對應的store() = runTest {
        val recording = recordingEngine()
        val clients = listOf(
            LKGeminiClient(apiKey = "test-key", engine = recording.engine) to false,
            LKGeminiClient(apiKey = "test-key", engine = recording.engine, shouldStoreResponses = false) to false,
            LKGeminiClient(apiKey = "test-key", engine = recording.engine, shouldStoreResponses = true) to true,
        )

        for ((client, expected) in clients) {
            client.stream(validRequest).collect()

            assertEquals(JsonPrimitive(expected), recording.requests.last().bodyJson.jsonObject["store"], client.toString())
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Two clients with their own engines
    @Test
    fun stream_兩個client各用自己的engine_請求各自送到自己的engine() = runTest {
        val recordingA = recordingEngine()
        val recordingB = recordingEngine()

        LKGeminiClient(apiKey = "key-a", engine = recordingA.engine).stream(validRequest).collect()
        LKGeminiClient(apiKey = "key-b", engine = recordingB.engine).stream(validRequest).collect()

        assertEquals(listOf("key-a"), recordingA.requests.map { it.headers["x-goog-api-key"] })
        assertEquals(listOf("key-b"), recordingB.requests.map { it.headers["x-goog-api-key"] })
    }

    // spectra-scenario: kotlin-gemini-provider / Describe a configured client and its errors
    @Test
    fun client與錯誤_設定了金鑰_描述與錯誤都不含金鑰且網址沒有查詢字串() = runTest {
        val apiKey = "AQ.secret-123"
        val body = """{"error":{"message":"API key not valid: $apiKey.","code":"authentication"}}"""
        val recording = LKAIRecordingEngine { respondStatus(401, body = body) }
        val client = LKGeminiClient(apiKey = apiKey, engine = recording.engine)

        val error = assertFailsWith<LKAIException.InvalidApiKey> { client.stream(validRequest).collect() }

        assertEquals("LKGeminiClient(shouldStoreResponses=false)", client.toString())
        assertEquals(
            "LKGeminiClient(shouldStoreResponses=true)",
            LKGeminiClient(apiKey = apiKey, engine = recording.engine, shouldStoreResponses = true).toString(),
        )
        assertFalse(error.message.orEmpty().contains(apiKey))
        assertFalse(error.toString().contains(apiKey))
        val sent = recording.requests.single()
        assertEquals(endpoint, sent.url.toString())
        assertEquals("", sent.url.encodedQuery)
    }

    // spectra-scenario: kotlin-gemini-provider / Describe a configured client and its errors
    @Test
    fun stream_設定了金鑰_金鑰只出現在xGoogApiKey標頭() = runTest {
        val apiKey = "AQ.secret-123"
        val recording = recordingEngine()

        LKGeminiClient(apiKey = apiKey, engine = recording.engine).stream(validRequest).collect()

        val sent = recording.requests.single()
        val headersWithKey = sent.headers.entries().filter { (_, values) -> values.any { it.contains(apiKey) } }
        assertEquals(listOf("x-goog-api-key"), headersWithKey.map { it.key.lowercase() })
        assertFalse(sent.url.toString().contains(apiKey))
        assertFalse(sent.bodyText.contains(apiKey))
    }

    // spectra-scenario: kotlin-gemini-provider / Reject an API key that is not visible ASCII
    // spectra-scenario: kotlin-gemini-provider / Reject an API key that is not visible ASCII / API keys outside visible ASCII
    @Test
    fun stream_金鑰含有可見ASCII以外的字元_不送出請求並丟出沒有cause的InvalidApiKey() = runTest {
        for (apiKey in listOf("AQ.key\n", " AQ.key", "AQ.key\u00A0")) {
            val recording = recordingEngine()

            val error = assertFailsWith<LKAIException.InvalidApiKey>("金鑰：${apiKey.encodeToByteArray().toList()}") {
                LKGeminiClient(apiKey = apiKey, engine = recording.engine).stream(validRequest).collect()
            }

            assertNull(error.cause)
            assertEquals(0, recording.requests.size)
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Validate the request before the API key
    @Test
    fun stream_金鑰結尾有LF且model是空字串_先丟出請求的InvalidRequest且不送出請求() = runTest {
        val recording = recordingEngine()
        val request = LKAIChatRequest(model = "", messages = validRequest.messages, maxOutputTokens = 16)

        val error = assertFailsWith<LKAIException.InvalidRequest> {
            LKGeminiClient(apiKey = "AQ.key\n", engine = recording.engine).stream(request).collect()
        }

        assertEquals("model must not be empty", error.developerMessage)
        assertEquals(0, recording.requests.size)
    }

    /** 每個請求都以完整的串流回應的 engine。 */
    private fun recordingEngine(): LKAIRecordingEngine =
        LKAIRecordingEngine { respondEvents(LKGeminiTestEvents.completeStream("Hi")) }
}
