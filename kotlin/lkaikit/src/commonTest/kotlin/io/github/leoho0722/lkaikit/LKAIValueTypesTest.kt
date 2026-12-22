package io.github.leoho0722.lkaikit

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertNull

class LKAIValueTypesTest {

    private val completion = LKAIChatCompletion(
        finishReason = LKAIFinishReason.COMPLETED,
        usage = LKAIUsage(inputTokens = 10, outputTokens = 5, cachedInputTokens = null, reasoningOutputTokens = null),
        respondingModel = "claude-haiku-5-5",
    )

    // spectra-scenario: kotlin-chat-client / Log a request that contains customer data
    @Test
    fun 含客戶資料的值_讀取toString_不含對話內容() {
        val message = LKAIMessage(role = LKAIMessageRole.USER, text = "Order for Alice")
        val request = LKAIChatRequest(
            model = "claude-haiku-5-5",
            messages = listOf(message),
            systemPrompt = "secret-system",
            maxOutputTokens = 16,
        )
        val delta = LKAIChatStreamEvent.TextDelta("Order for Alice")
        val response = LKAIChatResponse(text = "Order for Alice", completion = completion)

        for (text in listOf(request.toString(), message.toString(), delta.toString(), response.toString())) {
            assertFalse(text.contains("Alice"), "「$text」含有對話內容")
            assertFalse(text.contains("secret-system"), "「$text」含有系統指示")
        }
    }

    // spectra-scenario: kotlin-chat-client / Log a request that contains customer data
    @Test
    fun 值型別_讀取toString_列出文字長度與其他欄位() {
        val message = LKAIMessage(role = LKAIMessageRole.USER, text = "Order for Alice")
        val request = LKAIChatRequest(
            model = "claude-haiku-5-5",
            messages = listOf(message),
            systemPrompt = "secret-system",
            maxOutputTokens = 16,
            effort = LKAIEffort.LOW,
        )
        val usageText = "LKAIUsage(inputTokens=10, outputTokens=5, cachedInputTokens=null, reasoningOutputTokens=null)"
        val completionText = "LKAIChatCompletion(finishReason=COMPLETED, usage=$usageText, respondingModel=claude-haiku-5-5)"

        assertEquals("LKAIMessage(role=USER, textLength=15)", message.toString())
        assertEquals(
            "LKAIChatRequest(model=claude-haiku-5-5, messages=[LKAIMessage(role=USER, textLength=15)], " +
                "systemPromptLength=13, maxOutputTokens=16, effort=LOW)",
            request.toString(),
        )
        assertEquals(
            "LKAIChatRequest(model=m, messages=[], systemPromptLength=null, maxOutputTokens=1, effort=null)",
            LKAIChatRequest(model = "m", messages = emptyList(), maxOutputTokens = 1).toString(),
        )
        assertEquals("TextDelta(textLength=15)", LKAIChatStreamEvent.TextDelta("Order for Alice").toString())
        assertEquals(usageText, completion.usage.toString())
        assertEquals(completionText, completion.toString())
        assertEquals("Finished(completion=$completionText)", LKAIChatStreamEvent.Finished(completion).toString())
        assertEquals(
            "LKAIChatResponse(textLength=15, completion=$completionText)",
            LKAIChatResponse(text = "Order for Alice", completion = completion).toString(),
        )
    }

    // spectra-scenario: kotlin-chat-client / Compare values in tests
    @Test
    fun TextDelta_兩個相同文字_以等號比較相等() {
        assertEquals(LKAIChatStreamEvent.TextDelta("Hi"), LKAIChatStreamEvent.TextDelta("Hi"))
        assertEquals(LKAIChatStreamEvent.TextDelta("Hi").hashCode(), LKAIChatStreamEvent.TextDelta("Hi").hashCode())
        assertNotEquals(LKAIChatStreamEvent.TextDelta("Hi"), LKAIChatStreamEvent.TextDelta("Ho"))
    }

    // spectra-scenario: kotlin-chat-client / Compare values in tests
    @Test
    fun 其他值型別_每個欄位各差一個值_依值判斷相等() {
        val usage = LKAIUsage(inputTokens = 10, outputTokens = 5, cachedInputTokens = 2, reasoningOutputTokens = 3)
        val message = LKAIMessage(role = LKAIMessageRole.USER, text = "Hi")
        val request = LKAIChatRequest(
            model = "m",
            messages = listOf(message),
            systemPrompt = "s",
            maxOutputTokens = 16,
            effort = LKAIEffort.LOW,
        )
        val response = LKAIChatResponse(text = "Hi", completion = completion)

        // 新增欄位時，要在對應的那一組加一個只差那個欄位的值
        assertEqualByValue(
            usage,
            same = LKAIUsage(10, 5, 2, 3),
            differentByField = mapOf(
                "inputTokens" to LKAIUsage(11, 5, 2, 3),
                "outputTokens" to LKAIUsage(10, 6, 2, 3),
                "cachedInputTokens" to LKAIUsage(10, 5, null, 3),
                "reasoningOutputTokens" to LKAIUsage(10, 5, 2, null),
            ),
        )
        assertEqualByValue(
            message,
            same = LKAIMessage(LKAIMessageRole.USER, "Hi"),
            differentByField = mapOf(
                "role" to LKAIMessage(LKAIMessageRole.ASSISTANT, "Hi"),
                "text" to LKAIMessage(LKAIMessageRole.USER, "Ho"),
            ),
        )
        assertEqualByValue(
            request,
            same = LKAIChatRequest("m", listOf(LKAIMessage(LKAIMessageRole.USER, "Hi")), "s", 16, LKAIEffort.LOW),
            differentByField = mapOf(
                "model" to LKAIChatRequest("n", listOf(message), "s", 16, LKAIEffort.LOW),
                "messages" to LKAIChatRequest("m", listOf(message, message), "s", 16, LKAIEffort.LOW),
                "systemPrompt" to LKAIChatRequest("m", listOf(message), null, 16, LKAIEffort.LOW),
                "maxOutputTokens" to LKAIChatRequest("m", listOf(message), "s", 17, LKAIEffort.LOW),
                "effort" to LKAIChatRequest("m", listOf(message), "s", 16, LKAIEffort.HIGH),
            ),
        )
        assertEqualByValue(
            completion,
            same = LKAIChatCompletion(LKAIFinishReason.COMPLETED, LKAIUsage(10, 5, null, null), "claude-haiku-5-5"),
            differentByField = mapOf(
                "finishReason" to LKAIChatCompletion(LKAIFinishReason.MAX_OUTPUT_TOKENS, LKAIUsage(10, 5, null, null), "claude-haiku-5-5"),
                "usage" to LKAIChatCompletion(LKAIFinishReason.COMPLETED, null, "claude-haiku-5-5"),
                "respondingModel" to LKAIChatCompletion(LKAIFinishReason.COMPLETED, LKAIUsage(10, 5, null, null), null),
            ),
        )
        assertEqualByValue(
            response,
            same = LKAIChatResponse("Hi", completion),
            differentByField = mapOf(
                "text" to LKAIChatResponse("Ho", completion),
                "completion" to LKAIChatResponse("Hi", LKAIChatCompletion(LKAIFinishReason.COMPLETED, null, null)),
            ),
        )
        assertEqualByValue(
            LKAIChatStreamEvent.Finished(completion),
            same = LKAIChatStreamEvent.Finished(
                LKAIChatCompletion(LKAIFinishReason.COMPLETED, LKAIUsage(10, 5, null, null), "claude-haiku-5-5"),
            ),
            differentByField = mapOf(
                "completion" to LKAIChatStreamEvent.Finished(LKAIChatCompletion(LKAIFinishReason.COMPLETED, null, null)),
            ),
        )
        assertNotEquals<Any>(LKAIChatStreamEvent.TextDelta("Hi"), LKAIMessage(LKAIMessageRole.USER, "Hi"))
    }

    // spectra-scenario: kotlin-chat-client / Create a request without validating it
    @Test
    fun LKAIChatRequest_違反每條規則的內容_建立時不檢查() {
        val request = LKAIChatRequest(model = "", messages = emptyList(), maxOutputTokens = 0)

        assertEquals("", request.model)
        assertEquals(emptyList(), request.messages)
        assertNull(request.systemPrompt)
        assertEquals(0, request.maxOutputTokens)
        assertNull(request.effort)
    }

    // spectra-scenario: kotlin-chat-client / List the effort levels and roles
    @Test
    fun LKAIEffort與LKAIMessageRole_列出所有值_與spec的順序相同() {
        assertEquals(
            listOf("NO_REASONING", "MINIMAL", "LOW", "MEDIUM", "HIGH", "XHIGH", "MAX"),
            LKAIEffort.entries.map { it.name },
        )
        assertEquals(listOf("USER", "ASSISTANT"), LKAIMessageRole.entries.map { it.name })
    }

    // spectra-scenario: kotlin-chat-client / List the finish reasons
    @Test
    fun LKAIFinishReason_列出所有值_與spec的順序相同() {
        assertEquals(
            listOf("COMPLETED", "MAX_OUTPUT_TOKENS", "CONTEXT_WINDOW_EXCEEDED"),
            LKAIFinishReason.entries.map { it.name },
        )
    }

    // spectra-scenario: kotlin-anthropic-provider / Describe a configured client and its errors
    @Test
    fun LKAIApiKey_讀取toString_只顯示遮蔽文字() {
        val apiKey = LKAIApiKey("sk-ant-secret-123")

        assertEquals("LKAIApiKey(redacted)", apiKey.toString())
        assertEquals("sk-ant-secret-123", apiKey.headerValue())
    }

    /**
     * 確認 [value] 與 [same] 相等、雜湊值相同，並與 [differentByField] 的每個值都不相等。
     *
     * @param differentByField 欄位名稱對應「只有這個欄位和 [value] 不同」的值。
     */
    private fun assertEqualByValue(value: Any, same: Any, differentByField: Map<String, Any>) {
        assertEquals(value, same, value.toString())
        assertEquals(value.hashCode(), same.hashCode(), value.toString())
        for ((field, different) in differentByField) {
            assertNotEquals(value, different, "${value::class.simpleName} 只差 $field 時應該不相等")
        }
    }
}
