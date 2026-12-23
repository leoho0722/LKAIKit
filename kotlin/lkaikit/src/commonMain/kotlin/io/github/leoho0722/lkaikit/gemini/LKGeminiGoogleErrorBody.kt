package io.github.leoho0722.lkaikit.gemini

import io.github.leoho0722.lkaikit.LKAIDefaultHttpError
import io.github.leoho0722.lkaikit.LKAIException
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.longOrNull

/**
 * Google 通用的 HTTP 錯誤格式：`error.code` 是整數，最外層可以是物件，也可以是只有一個元素的陣列。
 * 請求還沒有到 Interactions API 就被擋下時（例如金鑰無效）會收到這種格式。移植自 Swift 版的 `LKGeminiGoogleErrorBody`。
 *
 * 和其他 JSON 不同，`details` 裡不合格的項目要略過、不能讓整份內容失敗，所以直接讀 JSON，不用
 * [io.github.leoho0722.lkaikit.LKAIJsonObjectReader]。
 *
 * @param isApiKeyInvalid `error.details` 有一個物件的 `reason` 是 `API_KEY_INVALID`。
 * @param message 給開發者看的訊息 `error.message`；沒有，或不是字串時為 `null`。
 */
internal class LKGeminiGoogleErrorBody(private val isApiKeyInvalid: Boolean, private val message: String?) {

    /**
     * 分類 HTTP 錯誤回應。金鑰無效優先於狀態碼，因為服務回應的狀態碼是 400，不是 401。
     *
     * @param statusCode HTTP 狀態碼。
     * @return 對應的錯誤；沒有更明確的規則時為 `null`，由共同流程改用預設分類。
     */
    fun httpException(statusCode: Int): LKAIException? =
        if (isApiKeyInvalid) {
            LKAIException.InvalidApiKey()
        } else {
            LKAIDefaultHttpError.invalidRequest(statusCode, developerMessage = message)
        }

    companion object {

        /**
         * 解析 HTTP 錯誤回應的內容。
         *
         * @param text 錯誤內容的文字。
         * @return 解析出的錯誤；不是 JSON 或不是這種格式時為 `null`。
         */
        fun parse(text: String): LKGeminiGoogleErrorBody? {
            val root = try {
                Json.parseToJsonElement(text)
            } catch (_: SerializationException) {
                return null
            }
            val body = if (root is JsonArray) root.firstOrNull() else root
            val error = (body as? JsonObject)?.get("error") as? JsonObject ?: return null
            val code = error["code"] as? JsonPrimitive
            if (code == null || code.isString || code.longOrNull == null) return null
            val details = error["details"] as? JsonArray
            return LKGeminiGoogleErrorBody(
                isApiKeyInvalid = details.orEmpty().any { (it as? JsonObject)?.get("reason") == JsonPrimitive("API_KEY_INVALID") },
                message = (error["message"] as? JsonPrimitive)?.takeIf { it.isString }?.content,
            )
        }
    }
}
