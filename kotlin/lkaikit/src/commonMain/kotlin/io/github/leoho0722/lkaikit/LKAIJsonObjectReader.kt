package io.github.leoho0722.lkaikit

import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.intOrNull

/**
 * 逐欄讀取 JSON 物件，欄位缺少或型別不符時丟出 [LKAIJsonFormatException]，規則與 Swift 版 `Decodable` 的解碼相同：
 * 選填的欄位沒有這個鍵或是 `null` 時為 `null`，有值但型別不符時是格式錯誤；字串形式的數字不算整數。
 * 有兩處不同：帶小數點的整數值（例如 `5.0`）Swift 版讀成 5，這裡是格式錯誤；
 * [stringOrNull] 把型別不符的欄位當成沒有，Swift 版沒有這種讀法。
 *
 * @param json 要讀取的物件。
 * @param path 這個物件在整份 JSON 中的位置，例如 `event.delta`，只用在錯誤說明。
 */
internal class LKAIJsonObjectReader(private val json: JsonObject, private val path: String) {

    /** 必填的物件欄位。 */
    fun requiredObject(key: String): LKAIJsonObjectReader =
        optionalObject(key) ?: throw LKAIJsonFormatException("$path has no object field $key")

    /** 選填的物件欄位。 */
    fun optionalObject(key: String): LKAIJsonObjectReader? {
        val value = presentValue(key) ?: return null
        val objectValue = value as? JsonObject ?: throw LKAIJsonFormatException("$path field $key is not an object")
        return LKAIJsonObjectReader(objectValue, "$path.$key")
    }

    /** 必填的字串欄位。 */
    fun requiredString(key: String): String =
        optionalString(key) ?: throw LKAIJsonFormatException("$path has no string field $key")

    /** 選填的字串欄位。 */
    fun optionalString(key: String): String? {
        val value = presentValue(key) ?: return null
        val primitive = value as? JsonPrimitive
        if (primitive == null || !primitive.isString) {
            throw LKAIJsonFormatException("$path field $key is not a string")
        }
        return primitive.content
    }

    /** 只在是字串時才讀取的欄位；沒有這個鍵、是 `null` 或型別不符時都是 `null`，用於文件沒有寫的欄位。 */
    fun stringOrNull(key: String): String? = (json[key] as? JsonPrimitive)?.takeIf { it.isString }?.content

    /** 選填的整數欄位；放不進 `Int` 或帶小數點（包括 `5.0`）時是格式錯誤。 */
    fun optionalInt(key: String): Int? {
        val value = presentValue(key) ?: return null
        val primitive = value as? JsonPrimitive
        if (primitive == null || primitive.isString) {
            throw LKAIJsonFormatException("$path field $key is not an integer")
        }
        return primitive.intOrNull ?: throw LKAIJsonFormatException("$path field $key is not an integer")
    }

    /** 必填的整數欄位；規則與 [optionalInt] 相同。 */
    fun requiredInt(key: String): Int =
        optionalInt(key) ?: throw LKAIJsonFormatException("$path has no integer field $key")

    /** 選填的物件陣列欄位；有任何一個項目不是物件（包括 `null`）時是格式錯誤。 */
    fun optionalObjectList(key: String): List<LKAIJsonObjectReader>? {
        val value = presentValue(key) ?: return null
        val array = value as? JsonArray ?: throw LKAIJsonFormatException("$path field $key is not an array")
        return array.mapIndexed { index, entry ->
            val objectValue = entry as? JsonObject
                ?: throw LKAIJsonFormatException("$path field $key has an entry that is not an object")
            LKAIJsonObjectReader(objectValue, "$path.$key[$index]")
        }
    }

    private fun presentValue(key: String): JsonElement? = json[key]?.takeIf { it !is JsonNull }

    companion object {

        /**
         * 解析一段 JSON 文字，最外層必須是物件。
         *
         * @param text 要解析的文字。
         * @param path 最外層物件的名稱，只用在錯誤說明。
         * @throws LKAIJsonFormatException 不是 JSON，或最外層不是物件時。
         */
        fun parse(text: String, path: String): LKAIJsonObjectReader {
            val element = try {
                Json.parseToJsonElement(text)
            } catch (_: SerializationException) {
                throw LKAIJsonFormatException("$path is not JSON")
            }
            val root = element as? JsonObject ?: throw LKAIJsonFormatException("$path is not a JSON object")
            return LKAIJsonObjectReader(root, path)
        }
    }
}

/**
 * [LKAIJsonObjectReader] 讀到格式錯誤的 JSON。呼叫端各自決定要回報成格式錯誤，還是改用其他規則。
 *
 * @param detail 哪個欄位不符合哪條規則；只寫欄位與規則，不寫 JSON 的內容，因為內容可能引用對話。
 */
internal class LKAIJsonFormatException(val detail: String) : Exception(detail)
