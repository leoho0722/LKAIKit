package io.github.leoho0722.lkaikit

/**
 * 保管 API 金鑰的包裝型別，[toString] 一律是 `LKAIApiKey(redacted)`，對應 Swift 版的 `LKAIAPIKey`。
 *
 * 多一層保護：之後有人在 client 的 [toString] 加上金鑰欄位，或把它放進例外，金鑰仍然只會顯示成遮蔽文字。
 *
 * 原始金鑰是 private：組 HTTP 請求只能經過 [headerValue] 讀取，送出前一定經過字元檢查；遮蔽文字中的金鑰用 [redactIn]。
 * 之後有其他用途時，另外開專用的方法，不要把原始值改回可以讀取。
 *
 * @param unredactedValue App 傳入的原始金鑰。
 */
internal class LKAIApiKey(private val unredactedValue: String) {

    /**
     * 放進請求標頭的值，也就是原始金鑰；供應商組請求時一律經過這裡讀取金鑰。
     *
     * 先檢查每個字元都是可見的 ASCII（U+0021 到 U+007E）：Ktor 與 OkHttp 檢查標頭值時丟出的例外，
     * 訊息含有整個值，不先擋下的話，結尾多了 LF 或含有非 ASCII 字元的金鑰會進到 [LKAIException] 的 `cause`。
     * 空字串通過檢查，由服務回答金鑰無效。
     *
     * @return 原始金鑰。
     * @throws LKAIException.InvalidApiKey 金鑰含有可見 ASCII 以外的字元時，不附 `cause`。
     */
    fun headerValue(): String {
        if (unredactedValue.any { it !in VISIBLE_ASCII }) {
            throw LKAIException.InvalidApiKey()
        }
        return unredactedValue
    }

    /**
     * 把文字中出現的金鑰都換成 `[REDACTED]`。
     *
     * @param text 可能含有金鑰的文字，例如服務回報的錯誤訊息。
     * @return 每一處金鑰都換掉的文字；沒有金鑰，或金鑰是空字串、只有空白時，內容不變。
     */
    fun redactIn(text: String): String =
        // 空字串會在每個位置插入 [REDACTED]，只有空白的金鑰會換掉一般文字的空白，都不能當成要換掉的文字；
        // 請求的檢查比 headerValue() 早，所以 headerValue() 會拒絕的金鑰也會走到這裡
        if (unredactedValue.isBlank()) text else text.replace(unredactedValue, "[REDACTED]")

    /** 固定是 `LKAIApiKey(redacted)`，刻意不含原始值，免得金鑰被寫進 log。 */
    override fun toString(): String = "LKAIApiKey(redacted)"

    private companion object {

        /** 標頭值允許的字元：可見的 ASCII，不含空白與控制字元。 */
        val VISIBLE_ASCII = '\u0021'..'\u007E'
    }
}
