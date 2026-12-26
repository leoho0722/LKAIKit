package io.github.leoho0722.lkaikit.anthropic

import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIEffort
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIMessage
import io.github.leoho0722.lkaikit.LKAIMessageRole
import io.github.leoho0722.lkaikit.LKAIRecordingEngine
import io.github.leoho0722.lkaikit.bodyJson
import io.github.leoho0722.lkaikit.bodyText
import io.github.leoho0722.lkaikit.describe
import io.github.leoho0722.lkaikit.respondEvents
import io.github.leoho0722.lkaikit.respondStatus
import io.github.leoho0722.lkaikit.validRequest
import io.ktor.client.engine.HttpClientEngine
import io.ktor.http.HttpMethod
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull

class LKAnthropicClientRequestTest {

    private val endpoint = "https://api.anthropic.com/v1/messages"

    // spectra-scenario: kotlin-anthropic-provider / Send a request with a system prompt
    @Test
    fun stream_有系統指示的請求_送出符合MessagesAPI的POST請求() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }
        val request = LKAIChatRequest(
            model = "claude-opus-5-5",
            messages = listOf(LKAIMessage(LKAIMessageRole.USER, "Hi")),
            systemPrompt = "Be brief.",
            maxOutputTokens = 1024,
        )

        LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(request).collect()

        val sent = recording.requests.single()
        assertEquals(HttpMethod.Post, sent.method)
        assertEquals(endpoint, sent.url.toString())
        assertEquals("test-key", sent.headers["x-api-key"])
        assertEquals("2026-10-21", sent.headers["anthropic-version"])
        assertEquals("application/json", sent.body.contentType.toString())
        assertEquals(
            Json.parseToJsonElement(
                """{"model":"claude-opus-5-5","max_tokens":1024,"system":"Be brief.",""" +
                    """"messages":[{"role":"user","content":"Hi"}],"stream":true}""",
            ),
            sent.bodyJson,
        )
    }

    // spectra-scenario: kotlin-anthropic-provider / Omit optional fields
    @Test
    fun stream_沒有系統指示與effort的多則訊息_省略選填欄位並依序送出訊息() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }
        val request = LKAIChatRequest(
            model = "claude-opus-5-5",
            messages = listOf(LKAIMessage(LKAIMessageRole.USER, "Hi"), LKAIMessage(LKAIMessageRole.ASSISTANT, "Hello")),
            maxOutputTokens = 1024,
        )

        LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(request).collect()

        val body = recording.requests.single().bodyJson.jsonObject
        assertFalse("system" in body)
        assertFalse("output_config" in body)
        assertEquals(
            Json.parseToJsonElement("""[{"role":"user","content":"Hi"},{"role":"assistant","content":"Hello"}]"""),
            body.getValue("messages"),
        )
    }

    // spectra-scenario: kotlin-anthropic-provider / Send the effort level
    // spectra-scenario: kotlin-anthropic-provider / Send the effort level / effort levels
    @Test
    fun stream_各種effort等級_送出對應的output_config且沒有其他取樣與beta設定() = runTest {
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
            val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }
            val request = LKAIChatRequest(
                model = "claude-opus-5-5",
                messages = validRequest.messages,
                maxOutputTokens = 1024,
                effort = effort,
            )

            LKAnthropicClient(apiKey = "test-key", engine = recording.engine).stream(request).collect()

            val sent = recording.requests.single()
            val body = sent.bodyJson.jsonObject
            assertEquals(Json.parseToJsonElement("""{"effort":"$name"}"""), body["output_config"], effort.name)
            for (key in listOf("temperature", "top_p", "top_k", "thinking", "fallbacks")) {
                assertFalse(key in body, "${effort.name} 的內容有 $key")
            }
            assertNull(sent.headers["anthropic-beta"], effort.name)
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Two clients with their own engines
    @Test
    fun stream_兩個client各用自己的engine_請求各自送到自己的engine() = runTest {
        val recordingA = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("A")) }
        val recordingB = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("B")) }

        LKAnthropicClient(apiKey = "key-a", engine = recordingA.engine).stream(validRequest).collect()
        LKAnthropicClient(apiKey = "key-b", engine = recordingB.engine).stream(validRequest).collect()

        assertEquals(listOf("key-a"), recordingA.requests.map { it.headers["x-api-key"] })
        assertEquals(listOf("key-b"), recordingB.requests.map { it.headers["x-api-key"] })
    }

    // spectra-scenario: kotlin-anthropic-provider / Describe a configured client and its errors
    @Test
    fun client與錯誤_設定了金鑰_描述與錯誤都不含金鑰且網址沒有查詢字串() = runTest {
        val apiKey = "sk-ant-secret-123"
        val recording = LKAIRecordingEngine { respondStatus(401) }
        val client = LKAnthropicClient(apiKey = apiKey, engine = recording.engine)

        val error = assertFailsWith<LKAIException.InvalidApiKey> { client.stream(validRequest).collect() }

        assertEquals("LKAnthropicClient()", client.toString())
        assertFalse(error.message.orEmpty().contains(apiKey))
        assertFalse(error.toString().contains(apiKey))
        val sent = recording.requests.single()
        assertEquals(endpoint, sent.url.toString())
        assertEquals("", sent.url.encodedQuery)
    }

    // spectra-scenario: kotlin-anthropic-provider / Describe a configured client and its errors
    @Test
    fun stream_設定了金鑰_金鑰只出現在xApiKey標頭() = runTest {
        val apiKey = "sk-ant-secret-123"
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }

        LKAnthropicClient(apiKey = apiKey, engine = recording.engine).stream(validRequest).collect()

        val sent = recording.requests.single()
        val headersWithKey = sent.headers.entries().filter { (_, values) -> values.any { it.contains(apiKey) } }
        assertEquals(listOf("x-api-key"), headersWithKey.map { it.key.lowercase() })
        assertFalse(sent.url.toString().contains(apiKey))
        assertFalse(sent.bodyText.contains(apiKey))
    }

    // spectra-scenario: kotlin-anthropic-provider / Reject an API key that is not visible ASCII
    // spectra-scenario: kotlin-anthropic-provider / Reject an API key that is not visible ASCII / API keys outside visible ASCII
    @Test
    fun stream_金鑰含有可見ASCII以外的字元_不送出請求並丟出沒有cause的InvalidApiKey() = runTest {
        val apiKeys = listOf(
            "sk-ant-key\n",
            "sk-ant-key\r\n",
            " sk-ant-key",
            "sk-ant\tkey",
            "sk-ant-key\u00A0",
        )

        for (apiKey in apiKeys) {
            val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }

            val error = assertFailsWith<LKAIException.InvalidApiKey>("金鑰：${apiKey.encodeToByteArray().toList()}") {
                LKAnthropicClient(apiKey = apiKey, engine = recording.engine).stream(validRequest).collect()
            }

            assertNull(error.cause)
            assertEquals(0, recording.requests.size)
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Validate the request before the API key
    @Test
    fun stream_金鑰結尾有LF且model是空字串_先丟出請求的InvalidRequest且不送出請求() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }
        val request = LKAIChatRequest(model = "", messages = validRequest.messages, maxOutputTokens = 16)

        val error = assertFailsWith<LKAIException.InvalidRequest> {
            LKAnthropicClient(apiKey = "sk-ant-key\n", engine = recording.engine).stream(request).collect()
        }

        assertEquals("model must not be empty", error.developerMessage)
        assertEquals(0, recording.requests.size)
    }

    // spectra-scenario: kotlin-anthropic-provider / Send a request with an access token
    @Test
    fun stream_以accessToken建立_送出帶Bearer且沒有xApiKey的請求() = runTest {
        val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }
        val request = LKAIChatRequest(
            model = "claude-opus-5-5",
            messages = listOf(LKAIMessage(LKAIMessageRole.USER, "Hi")),
            systemPrompt = "Be brief.",
            maxOutputTokens = 1024,
        )

        LKAnthropicClient.withAccessToken(accessToken = "test-token", engine = recording.engine).stream(request).collect()

        val sent = recording.requests.single()
        assertEquals(HttpMethod.Post, sent.method)
        assertEquals(endpoint, sent.url.toString())
        assertEquals("Bearer test-token", sent.headers["Authorization"])
        assertNull(sent.headers["x-api-key"])
        assertNull(sent.headers["anthropic-beta"])
        assertEquals("2026-10-21", sent.headers["anthropic-version"])
        assertEquals("application/json", sent.body.contentType.toString())
        assertEquals(
            Json.parseToJsonElement(
                """{"model":"claude-opus-5-5","max_tokens":1024,"system":"Be brief.",""" +
                    """"messages":[{"role":"user","content":"Hi"}],"stream":true}""",
            ),
            sent.bodyJson,
        )
    }

    // spectra-scenario: kotlin-anthropic-provider / Select the header by how the client was created
    // spectra-scenario: kotlin-anthropic-provider / Select the header by how the client was created / credential headers
    @Test
    fun stream_各種建立方式與憑證_憑證只出現在建立方式對應的標頭() = runTest {
        val fromApiKey = { credential: String, engine: HttpClientEngine -> LKAnthropicClient(credential, engine) }
        val fromAccessToken = { credential: String, engine: HttpClientEngine ->
            LKAnthropicClient.withAccessToken(credential, engine)
        }
        // 建立方式、憑證與預期的標頭；憑證的開頭文字像另一種時仍照建立方式送出
        val cases = listOf(
            Triple(fromApiKey, "sk-ant-api03-test", "x-api-key" to "sk-ant-api03-test"),
            Triple(fromApiKey, "sk-ant-oat01-test", "x-api-key" to "sk-ant-oat01-test"),
            Triple(fromAccessToken, "sk-ant-oat01-test", "authorization" to "Bearer sk-ant-oat01-test"),
            Triple(fromAccessToken, "sk-ant-api03-test", "authorization" to "Bearer sk-ant-api03-test"),
        )

        for ((makeClient, credential, expected) in cases) {
            val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }

            makeClient(credential, recording.engine).stream(validRequest).collect()

            val sent = recording.requests.single()
            val credentialHeaders = sent.headers.entries()
                .filter { (name, values) ->
                    name.lowercase() in listOf("x-api-key", "authorization") || values.any { credential in it }
                }
                .map { (name, values) -> name.lowercase() to values.single() }
            assertEquals(listOf(expected), credentialHeaders)
            assertFalse(credential in sent.url.toString())
            assertFalse(credential in sent.bodyText)
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Report an access token that the API rejects
    // spectra-scenario: kotlin-anthropic-provider / Report an access token that the API rejects / rejected access tokens
    @Test
    fun stream_服務拒絕accessToken_依error類型分類且描述與錯誤都不含token() = runTest {
        val accessToken = "sk-ant-oat01-secret-123"
        val cases = listOf(
            Triple(401, """"type":"authentication_error","message":"Token $accessToken has expired."""", "InvalidApiKey"),
            Triple(403, """"type":"permission_error","message":"Token $accessToken has no access."""", "PermissionDenied"),
            Triple(
                400,
                """"type":"invalid_request_error","message":"Token $accessToken is malformed."""",
                "InvalidRequest(developerMessage=Token [REDACTED] is malformed.)",
            ),
        )

        for ((status, detail, expected) in cases) {
            val recording = LKAIRecordingEngine { respondStatus(status, """{"type":"error","error":{$detail}}""") }
            val client = LKAnthropicClient.withAccessToken(accessToken, recording.engine)

            val error = assertFailsWith<LKAIException> { client.stream(validRequest).collect() }

            assertEquals("LKAnthropicClient()", client.toString())
            assertEquals(expected, error.describe())
            assertFalse(error.message.orEmpty().contains(accessToken))
            assertFalse(error.toString().contains(accessToken))
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Reject an access token that is not visible ASCII
    // spectra-scenario: kotlin-anthropic-provider / Reject an access token that is not visible ASCII / access tokens outside visible ASCII
    @Test
    fun stream_accessToken含有可見ASCII以外的字元_不送出請求並丟出沒有cause的InvalidApiKey() = runTest {
        for (accessToken in listOf("sk-ant-oat01-token\n", " sk-ant-oat01-token", "sk-ant-oat01-token\u00A0")) {
            val recording = LKAIRecordingEngine { respondEvents(LKAnthropicTestEvents.completeStream("Hi")) }

            val error = assertFailsWith<LKAIException.InvalidApiKey>("token：${accessToken.encodeToByteArray().toList()}") {
                LKAnthropicClient.withAccessToken(accessToken, recording.engine).stream(validRequest).collect()
            }

            assertNull(error.cause)
            assertEquals(0, recording.requests.size)
        }
    }
}
