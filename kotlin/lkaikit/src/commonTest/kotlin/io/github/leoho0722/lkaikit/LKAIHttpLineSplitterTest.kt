package io.github.leoho0722.lkaikit

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試資料照抄 Swift 版的 `LKAIHTTPLineSplitterTests`，另外加上多種無效 UTF-8 的替換結果。 */
class LKAIHttpLineSplitterTest {

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun append_CR與LF_依規則切出預期的行() {
        val cases = listOf(
            // CRLF 只算一次換行，空行保留
            "a\r\n\r\nb\n" to listOf("a", "", "b"),
            "a\n\nb" to listOf("a", "", "b"),
            // 單獨的 CR 也算一次換行
            "a\rb" to listOf("a", "b"),
            // 連續兩個 CR 之間產生空行
            "a\r\rb" to listOf("a", "", "b"),
            // 只有一個 LF 時切出一個空行，空輸入不切出任何行
            "\n" to listOf(""),
            "" to emptyList(),
        )

        for ((input, expected) in cases) {
            assertEquals(expected, splitLines(input.encodeToByteArray()), "輸入：${input.escapeLineBreaks()}")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun append_Unicode分隔符與中文_保留在同一行() {
        val cases = listOf(
            "x\u2028y\n" to listOf("x\u2028y"),
            "x\u2029y\n" to listOf("x\u2029y"),
            "x\u0085y\n" to listOf("x\u0085y"),
            "中文\n" to listOf("中文"),
        )

        for ((input, expected) in cases) {
            assertEquals(expected, splitLines(input.encodeToByteArray()), "輸入：${input.escapeLineBreaks()}")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun append_CR後接LF_只算一次換行() {
        val splitter = LKAIHttpLineSplitter()
        splitter.append('a'.code.toByte())
        splitter.append(CR)

        val line = splitter.append(LF)

        assertNull(line)
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun append_遇到CR_立即回傳目前的行() {
        val splitter = LKAIHttpLineSplitter()
        splitter.append('a'.code.toByte())

        val line = splitter.append(CR)

        assertEquals("a", line)
    }

    // spectra-scenario: kotlin-anthropic-provider / Replace ill-formed UTF-8 the same way on every target / ill-formed bytes
    @Test
    fun append_無效的UTF8位元組_每段無效片段以一個替代字元取代() {
        // 預期值是 Swift 的 String(decoding:as: UTF8.self) 對同樣位元組的結果
        val cases = listOf(
            bytes(0xFF) to "\uFFFD",
            // 被截斷的三位元組字元
            bytes(0xE4, 0xB8) to "\uFFFD",
            bytes(0xE4, 0xB8, 0x61) to "\uFFFDa",
            // overlong 編碼
            bytes(0xC0, 0xAF) to "\uFFFD\uFFFD",
            // surrogate 的編碼
            bytes(0xED, 0xA0, 0x80) to "\uFFFD\uFFFD\uFFFD",
            // 大於 U+10FFFF
            bytes(0xF4, 0x90, 0x80, 0x80) to "\uFFFD\uFFFD\uFFFD\uFFFD",
            // 單獨的接續位元組
            bytes(0x61, 0x80, 0x62) to "a\uFFFDb",
        )

        for ((input, expected) in cases) {
            assertEquals(listOf(expected), splitLines(input + LF), "輸入：${input.joinToString(" ") { it.toHex() }}")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun finish_有未換行的內容_回傳該內容() {
        val splitter = LKAIHttpLineSplitter()
        for (byte in "a\nb".encodeToByteArray()) {
            splitter.append(byte)
        }

        val rest = splitter.finish()

        assertEquals("b", rest)
    }

    // spectra-scenario: kotlin-anthropic-provider / Parse the same events from different line endings
    @Test
    fun finish_沒有未換行的內容_回傳null() {
        val splitter = LKAIHttpLineSplitter()
        for (byte in "a\n".encodeToByteArray()) {
            splitter.append(byte)
        }

        val rest = splitter.finish()

        assertNull(rest)
    }

    /** 把位元組一個一個交給切行器，收集切出的每一行，最後加上 `finish()` 交出的未換行內容。 */
    private fun splitLines(bytes: ByteArray): List<String> {
        val splitter = LKAIHttpLineSplitter()
        val lines = mutableListOf<String>()
        for (byte in bytes) {
            splitter.append(byte)?.let(lines::add)
        }
        splitter.finish()?.let(lines::add)
        return lines
    }

    private fun bytes(vararg values: Int): ByteArray = ByteArray(values.size) { values[it].toByte() }

    private fun Byte.toHex(): String = (toInt() and 0xFF).toString(16).uppercase().padStart(2, '0')

    private fun String.escapeLineBreaks(): String = replace("\r", "\\r").replace("\n", "\\n")

    private companion object {
        const val CR: Byte = 0x0D
        const val LF: Byte = 0x0A
    }
}
