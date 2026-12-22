package io.github.leoho0722.lkaikit

/**
 * 把 UTF-8 位元組解碼成文字，每段最長的無效片段（maximal subpart）換成一個替代字元 U+FFFD。
 *
 * 規則是 Unicode 建議的做法，也是 WHATWG Encoding Standard 的 UTF-8 decoder，結果與 Swift 的
 * `String(decoding:as: UTF8.self)` 相同。只用 common 的 Kotlin，每個 target 的結果都相同；
 * 不用 `ByteArray.decodeToString()`，因為 JDK 的解碼器把編碼成 UTF-8 的 surrogate 整段換成一個 U+FFFD，
 * 和 iOS 與 Swift 不同（見 design「SSE 的切行與解析照 Swift 版移植」）。
 */
internal object LKAIUtf8Decoder {

    private const val REPLACEMENT_CHARACTER = '\uFFFD'

    /**
     * 解碼 [bytes] 中 [startIndex]（含）到 [endIndex]（不含）的位元組。
     *
     * 範圍在多位元組字元的中間結束時，被截斷的部分換成一個 U+FFFD。
     */
    fun decode(bytes: ByteArray, startIndex: Int = 0, endIndex: Int = bytes.size): String {
        val builder = StringBuilder(endIndex - startIndex)
        var index = startIndex
        while (index < endIndex) {
            val lead = bytes[index].toInt() and 0xFF
            if (lead < 0x80) {
                builder.append(lead.toChar())
                index += 1
                continue
            }
            // 依開頭位元組決定後面還要幾個接續位元組，以及第一個接續位元組的範圍；
            // 第一個接續位元組的範圍排除了 overlong、surrogate 與大於 U+10FFFF 的編碼
            val continuationCount: Int
            var codePoint: Int
            var lowerBound = 0x80
            var upperBound = 0xBF
            when (lead) {
                in 0xC2..0xDF -> {
                    continuationCount = 1
                    codePoint = lead and 0x1F
                }
                in 0xE0..0xEF -> {
                    continuationCount = 2
                    codePoint = lead and 0x0F
                    if (lead == 0xE0) lowerBound = 0xA0
                    if (lead == 0xED) upperBound = 0x9F
                }
                in 0xF0..0xF4 -> {
                    continuationCount = 3
                    codePoint = lead and 0x07
                    if (lead == 0xF0) lowerBound = 0x90
                    if (lead == 0xF4) upperBound = 0x8F
                }
                else -> {
                    // 單獨的接續位元組（0x80 到 0xBF）、overlong 的開頭（0xC0、0xC1）與 0xF5 以上，各自換成一個 U+FFFD
                    builder.append(REPLACEMENT_CHARACTER)
                    index += 1
                    continue
                }
            }
            var next = index + 1
            var seen = 0
            while (seen < continuationCount && next < endIndex) {
                val byte = bytes[next].toInt() and 0xFF
                if (byte < lowerBound || byte > upperBound) {
                    break
                }
                codePoint = (codePoint shl 6) or (byte and 0x3F)
                lowerBound = 0x80
                upperBound = 0xBF
                next += 1
                seen += 1
            }
            if (seen < continuationCount) {
                // 開頭與已經接受的接續位元組是一段最長的無效片段，換成一個 U+FFFD；
                // 不符合的那個位元組不在這一段裡，下一輪從它重新判斷
                builder.append(REPLACEMENT_CHARACTER)
            } else {
                appendCodePoint(builder, codePoint)
            }
            index = next
        }
        return builder.toString()
    }

    /** 把一個 code point 以 UTF-16 加到 [builder]，U+10000 以上拆成 surrogate pair。 */
    private fun appendCodePoint(builder: StringBuilder, codePoint: Int) {
        if (codePoint < 0x10000) {
            builder.append(codePoint.toChar())
            return
        }
        val offset = codePoint - 0x10000
        builder.append((0xD800 + (offset shr 10)).toChar())
        builder.append((0xDC00 + (offset and 0x3FF)).toChar())
    }
}
