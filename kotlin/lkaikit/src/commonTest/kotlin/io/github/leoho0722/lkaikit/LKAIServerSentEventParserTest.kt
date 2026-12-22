package io.github.leoho0722.lkaikit

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull

/** 測試資料照抄 Swift 版的 `LKAIServerSentEventParserTests`。 */
class LKAIServerSentEventParserTest {

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun parse_註解行與其他欄位_略過且不影響事件() {
        val cases = listOf(
            // 冒號開頭的行是註解，只有一個冒號的行也是
            listOf(": ping", "data: a", "") to listOf(LKAIServerSentEvent(event = null, data = "a")),
            listOf(":", "data: a", "") to listOf(LKAIServerSentEvent(event = null, data = "a")),
            listOf("event: x", ": ping", "data: a", "") to listOf(LKAIServerSentEvent(event = "x", data = "a")),
            // id、retry 與未知欄位略過
            listOf("id: 1", "retry: 10", "foo: bar", "data: x", "") to listOf(LKAIServerSentEvent(event = null, data = "x")),
        )

        for ((lines, expected) in cases) {
            assertEquals(expected, parse(lines), "輸入：$lines")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun parse_欄位名與值_依冒號與空白規則解析() {
        val cases = listOf(
            // event 與 data 組成一個事件
            listOf("event: message", "data: hi", "") to listOf(LKAIServerSentEvent(event = "message", data = "hi")),
            // 多個 data 以 LF 接起來
            listOf("data: a", "data: b", "") to listOf(LKAIServerSentEvent(event = null, data = "a\nb")),
            // 冒號後只移除一個空白
            listOf("data:  x", "") to listOf(LKAIServerSentEvent(event = null, data = " x")),
            listOf("data:x", "") to listOf(LKAIServerSentEvent(event = null, data = "x")),
            // 值裡的冒號保留
            listOf("data: a:b", "") to listOf(LKAIServerSentEvent(event = null, data = "a:b")),
            // 沒有冒號的行，整行是欄位名，值為空
            listOf("data", "") to listOf(LKAIServerSentEvent(event = null, data = "")),
            // 冒號後的值為空
            listOf("data:", "") to listOf(LKAIServerSentEvent(event = null, data = "")),
            // 多位元組字元與 U+2028 都留在值裡
            listOf("event: 事件", "data: 中文 \u2028 資料", "") to
                listOf(LKAIServerSentEvent(event = "事件", data = "中文 \u2028 資料")),
        )

        for ((lines, expected) in cases) {
            assertEquals(expected, parse(lines), "輸入：$lines")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun parse_空行_依資料與事件名稱決定送出與否() {
        val cases = listOf(
            // 空行而沒有任何資料，不送出
            listOf("", "", "data: a", "") to listOf(LKAIServerSentEvent(event = null, data = "a")),
            listOf("", "") to emptyList(),
            // 只有 event 沒有 data，空行不送出，事件名稱不沿用到下一個事件
            listOf("event: x", "", "data: y", "") to listOf(LKAIServerSentEvent(event = null, data = "y")),
            // 送出後事件名稱與資料都清除
            listOf("event: a", "data: 1", "", "data: 2", "") to
                listOf(LKAIServerSentEvent(event = "a", data = "1"), LKAIServerSentEvent(event = null, data = "2")),
        )

        for ((lines, expected) in cases) {
            assertEquals(expected, parse(lines), "輸入：$lines")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun finish_有未收尾的事件_丟棄且之後的空行不送出() {
        val parser = LKAIServerSentEventParser()
        parser.parse("event: x")
        parser.parse("data: y")

        parser.finish()
        val event = parser.parse("")

        assertNull(event)
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun finish_丟棄後再輸入資料_事件名稱不沿用() {
        val parser = LKAIServerSentEventParser()
        parser.parse("event: x")
        parser.parse("data: y")
        parser.finish()
        parser.parse("data: z")

        val event = parser.parse("")

        assertEquals(LKAIServerSentEvent(event = null, data = "z"), event)
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun LKAIServerSentEvent_讀取toString_不含資料的內容() {
        val text = LKAIServerSentEvent(event = "content_block_delta", data = "Order for Alice").toString()

        assertEquals("LKAIServerSentEvent(event=content_block_delta, dataLength=15)", text)
        assertFalse(text.contains("Alice"))
    }

    private fun parse(lines: List<String>): List<LKAIServerSentEvent> {
        val parser = LKAIServerSentEventParser()
        return lines.mapNotNull(parser::parse)
    }
}
