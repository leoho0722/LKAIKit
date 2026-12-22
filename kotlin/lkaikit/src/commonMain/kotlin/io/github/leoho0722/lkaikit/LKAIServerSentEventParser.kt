package io.github.leoho0722.lkaikit

/**
 * 依 WHATWG HTML 規格的 event stream 規則，把一行一行的文字組成 Server-Sent Event 事件。
 * 移植自 Swift 版的 `LKAIServerSentEventParser`。
 *
 * 不處理 `id` 與 `retry` 欄位，因為函式庫不做自動重新連線。
 * 串流結束時呼叫 [finish]，依規格丟棄尚未以空行收尾的事件。
 */
internal class LKAIServerSentEventParser {

    /** 目前這段事件的名稱，還沒有 `event` 欄位時為 `null`。 */
    private var eventName: String? = null

    /** 目前這段事件的資料，每個 `data` 欄位的值後面都接一個 LF，還沒有 `data` 欄位時是空的。 */
    private val dataBuffer = StringBuilder()

    /**
     * 輸入一行；這一行是空行、而且有資料可送時回傳事件，否則回傳 `null`。
     *
     * @param line 一行文字，不含 CR 與 LF。
     * @return 要送出的事件；這一行不是空行，或沒有資料可送時為 `null`。
     */
    fun parse(line: String): LKAIServerSentEvent? {
        if (line.isEmpty()) {
            return dispatchEvent()
        }
        // 以冒號開頭的行是註解，直接略過
        if (line[0] == ':') {
            return null
        }
        // 冒號和空白都是 ASCII，不會是 surrogate pair 的一半，所以直接比對字元
        val colon = line.indexOf(':')
        if (colon >= 0) {
            var valueStart = colon + 1
            // 值開頭只移除一個空白，其餘的空白保留
            if (valueStart < line.length && line[valueStart] == ' ') {
                valueStart += 1
            }
            applyField(line.substring(0, colon), line.substring(valueStart))
        } else {
            // 沒有冒號時，整行是欄位名，值為空
            applyField(line, "")
        }
        return null
    }

    /** 串流結束時，丟棄尚未以空行收尾的事件名稱與資料，不送出。 */
    fun finish() {
        eventName = null
        dataBuffer.clear()
    }

    /** 依欄位名套用值：`event` 設定事件名稱，`data` 把值接到資料緩衝，其他欄位略過。 */
    private fun applyField(field: String, value: String) {
        when (field) {
            "event" -> eventName = value
            "data" -> dataBuffer.append(value).append('\n')
        }
    }

    /** 遇到空行時，有資料就送出事件並清空；沒有資料就只清除事件名稱。 */
    private fun dispatchEvent(): LKAIServerSentEvent? {
        if (dataBuffer.isEmpty()) {
            eventName = null
            return null
        }
        // 每個 data 欄位的值後面都接了一個 LF，送出前去掉最後那一個
        val event = LKAIServerSentEvent(event = eventName, data = dataBuffer.substring(0, dataBuffer.length - 1))
        eventName = null
        dataBuffer.clear()
        return event
    }
}
