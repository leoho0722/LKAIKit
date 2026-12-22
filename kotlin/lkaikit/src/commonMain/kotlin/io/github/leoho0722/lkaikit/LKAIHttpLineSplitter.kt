package io.github.leoho0722.lkaikit

/**
 * 把收到的位元組切成一行一行的文字，每次收一個位元組，遇到 CR（`\r`，0x0D）、LF（`\n`，0x0A）或 CRLF 就結束一行。
 * 移植自 Swift 版的 `LKAIHTTPLineSplitter`，兩版對同一段位元組切出相同的行。
 *
 * CR 後面緊接 LF 時只算一次換行，即使兩者分在兩次讀取；空行會保留，事件串流要靠空行判斷事件結束。
 * U+2028、U+2029、U+0085 不算換行，中文等多位元組字元會完整留在同一行。
 * 不用 Ktor 的 `readLineStrict`：它預設不把單獨的 CR 當成行尾。
 */
internal class LKAIHttpLineSplitter {

    /** 目前這一行已經收到、還沒結束的位元組，有效的長度是 [pendingCount]。 */
    private var pendingBytes = ByteArray(INITIAL_CAPACITY)

    /** [pendingBytes] 中有效的位元組數。 */
    private var pendingCount = 0

    /** 上一個位元組是否為 CR，是的話緊接著的 LF 是 CRLF 的後半，要略過。 */
    private var isAfterCarriageReturn = false

    /**
     * 輸入一個位元組；這個位元組讓一行結束時回傳那一行，否則回傳 `null`。
     *
     * 收到 CR 就立即交出那一行，不等下一個位元組，避免串流延遲。
     *
     * @return 剛結束的那一行，不含 CR 與 LF；這個位元組沒有讓一行結束時為 `null`。
     */
    fun append(byte: Byte): String? {
        if (byte == LF) {
            // 緊接在 CR 之後的 LF 是 CRLF 的後半，那一行在 CR 時已經結束，這裡只略過它
            if (isAfterCarriageReturn) {
                isAfterCarriageReturn = false
                return null
            }
            return takeLine()
        }
        if (byte == CR) {
            isAfterCarriageReturn = true
            return takeLine()
        }
        isAfterCarriageReturn = false
        if (pendingCount == pendingBytes.size) {
            pendingBytes = pendingBytes.copyOf(pendingBytes.size * 2)
        }
        pendingBytes[pendingCount] = byte
        pendingCount += 1
        return null
    }

    /**
     * 串流結束時，交出還沒結束的最後一段內容。
     *
     * @return 最後一段還沒結束的內容，不含 CR 與 LF；沒有內容時為 `null`。
     */
    fun finish(): String? {
        isAfterCarriageReturn = false
        if (pendingCount == 0) {
            return null
        }
        return takeLine()
    }

    /** 把目前累積的位元組以 [LKAIUtf8Decoder] 解碼成一行並清空；每段最長的無效片段換成一個替代字元 U+FFFD。 */
    private fun takeLine(): String {
        val line = LKAIUtf8Decoder.decode(pendingBytes, startIndex = 0, endIndex = pendingCount)
        pendingCount = 0
        return line
    }

    private companion object {
        const val CR: Byte = 0x0D
        const val LF: Byte = 0x0A

        /** 一般的事件一行在 1 KiB 以內，較長的行再加倍成長。 */
        const val INITIAL_CAPACITY = 1024
    }
}
