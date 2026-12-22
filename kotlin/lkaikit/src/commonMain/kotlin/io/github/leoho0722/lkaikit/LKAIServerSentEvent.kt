package io.github.leoho0722.lkaikit

/**
 * 一筆 Server-Sent Event 事件，由 [LKAIServerSentEventParser] 從一行一行的文字組成。
 *
 * 依值判斷相等；[toString] 只列出事件名稱與資料長度，資料可能含有對話內容。
 *
 * @property event 事件名稱，沒有 `event` 欄位時為 `null`。
 * @property data 事件的資料，多個 `data` 欄位的值以 LF 接起來。
 */
internal class LKAIServerSentEvent(
    val event: String?,
    val data: String,
) {

    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is LKAIServerSentEvent) return false
        return event == other.event && data == other.data
    }

    override fun hashCode(): Int = 31 * (event?.hashCode() ?: 0) + data.hashCode()

    override fun toString(): String = "LKAIServerSentEvent(event=$event, dataLength=${data.length})"
}
