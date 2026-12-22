package io.github.leoho0722.lkaikit

import kotlin.test.Test
import kotlin.test.assertEquals

/** 預期值都是 Swift 的 `String(decoding:as: UTF8.self)` 對同樣位元組的結果（2026-12-22 以 Swift 實際執行取得）。 */
class LKAIUtf8DecoderTest {

    // spectra-scenario: kotlin-anthropic-provider / Replace ill-formed UTF-8 the same way on every target
    @Test
    fun decode_一到四個位元組的合法字元與邊界值_解出相同的字元() {
        val cases = listOf(
            bytes(0x61) to "a",
            // 兩個位元組的最小與最大值
            bytes(0xC2, 0x80) to "\u0080",
            bytes(0xDF, 0xBF) to "\u07FF",
            // 三個位元組的最小值、surrogate 前後與最大值
            bytes(0xE0, 0xA0, 0x80) to "\u0800",
            bytes(0xED, 0x9F, 0xBF) to "\uD7FF",
            bytes(0xEE, 0x80, 0x80) to "\uE000",
            bytes(0xEF, 0xBF, 0xBF) to "\uFFFF",
            // 四個位元組的最小值、emoji 與最大值，以 surrogate pair 表示
            bytes(0xF0, 0x90, 0x80, 0x80) to "\uD800\uDC00",
            bytes(0xF0, 0x9F, 0x98, 0x80) to "\uD83D\uDE00",
            bytes(0xF4, 0x8F, 0xBF, 0xBF) to "\uDBFF\uDFFF",
        )

        for ((input, expected) in cases) {
            assertEquals(expected, LKAIUtf8Decoder.decode(input), "輸入：${input.toHexText()}")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Replace ill-formed UTF-8 the same way on every target
    @Test
    fun decode_混合各種長度的文字_與原文相同() {
        val text = "Hello，中文 \uD83D\uDE00 é\u2028\u0085"

        assertEquals(text, LKAIUtf8Decoder.decode(text.encodeToByteArray()))
    }

    // spectra-scenario: kotlin-anthropic-provider / Replace ill-formed UTF-8 the same way on every target / ill-formed bytes
    @Test
    fun decode_不合法的位元組_每段最長的無效片段換成一個替代字元() {
        val cases = listOf(
            // spec 的 Example 列出的五列
            bytes(0xFF) to replacement(1),
            bytes(0xE4, 0xB8, 0x61) to replacement(1) + "a",
            bytes(0xC0, 0xAF) to replacement(2),
            bytes(0xED, 0xA0, 0x80) to replacement(3),
            bytes(0xF4, 0x90, 0x80, 0x80) to replacement(4),
            // 截斷：在結尾或被 ASCII 打斷
            bytes(0xC2) to replacement(1),
            bytes(0xE4, 0xB8) to replacement(1),
            bytes(0xF0, 0x9F, 0x98) to replacement(1),
            bytes(0xF0, 0x9F, 0x61) to replacement(1) + "a",
            // overlong
            bytes(0xC1, 0xBF) to replacement(2),
            bytes(0xE0, 0x80, 0x80) to replacement(3),
            bytes(0xE0, 0x9F, 0xBF) to replacement(3),
            bytes(0xF0, 0x80, 0x80, 0x80) to replacement(4),
            // 編碼成 UTF-8 的 surrogate pair（CESU-8）
            bytes(0xED, 0xA0, 0x80, 0xED, 0xB0, 0x80) to replacement(6),
            // 不合法的開頭位元組與單獨的接續位元組
            bytes(0xF5, 0x80) to replacement(2),
            bytes(0xFE, 0xFF) to replacement(2),
            bytes(0x61, 0x80, 0x62) to "a" + replacement(1) + "b",
        )

        for ((input, expected) in cases) {
            assertEquals(expected, LKAIUtf8Decoder.decode(input), "輸入：${input.toHexText()}")
        }
    }

    // spectra-scenario: kotlin-anthropic-provider / Replace ill-formed UTF-8 the same way on every target
    @Test
    fun decode_指定範圍_只解碼範圍內的位元組() {
        // x、a、中（E4 B8 AD）、y
        val input = bytes(0x78, 0x61, 0xE4, 0xB8, 0xAD, 0x79)

        assertEquals("a中", LKAIUtf8Decoder.decode(input, startIndex = 1, endIndex = 5))
        // 範圍在多位元組字元的中間結束時，被截斷的部分換成一個替代字元
        assertEquals("a" + replacement(1), LKAIUtf8Decoder.decode(input, startIndex = 1, endIndex = 4))
        assertEquals("", LKAIUtf8Decoder.decode(input, startIndex = 3, endIndex = 3))
    }

    private fun bytes(vararg values: Int): ByteArray = ByteArray(values.size) { values[it].toByte() }

    private fun replacement(count: Int): String = "\uFFFD".repeat(count)

    private fun ByteArray.toHexText(): String =
        joinToString(" ") { (it.toInt() and 0xFF).toString(16).uppercase().padStart(2, '0') }
}
