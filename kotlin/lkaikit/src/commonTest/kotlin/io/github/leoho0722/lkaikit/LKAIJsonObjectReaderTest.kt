package io.github.leoho0722.lkaikit

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

class LKAIJsonObjectReaderTest {

    // spectra-scenario: kotlin-gemini-provider / Skip lifecycle and thought events
    @Test
    fun requiredInt_欄位是整數_回傳那個整數() {
        assertEquals(12, reader("""{"count":12}""").requiredInt("count"))
        assertEquals(0, reader("""{"count":0}""").requiredInt("count"))
    }

    // spectra-scenario: kotlin-gemini-provider / Malformed events
    @Test
    fun requiredInt_缺少或是null或型別不符_丟出格式錯誤() {
        val cases = listOf(
            "{}" to "event has no integer field count",
            """{"count":null}""" to "event has no integer field count",
            """{"count":"12"}""" to "event field count is not an integer",
            """{"count":1.5}""" to "event field count is not an integer",
            """{"count":true}""" to "event field count is not an integer",
            """{"count":{}}""" to "event field count is not an integer",
            """{"count":2147483648}""" to "event field count is not an integer",
        )

        for ((json, expected) in cases) {
            val error = assertFailsWith<LKAIJsonFormatException>(json) { reader(json).requiredInt("count") }

            assertEquals(expected, error.detail, json)
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Deliver text carried by the start of a model output step
    @Test
    fun optionalObjectList_欄位是物件的陣列_依序回傳每個物件() {
        val list = reader("""{"items":[{"id":"a"},{"id":"b"}]}""").optionalObjectList("items")

        assertEquals(listOf("a", "b"), list?.map { it.requiredString("id") })
        assertEquals(0, reader("""{"items":[]}""").optionalObjectList("items")?.size)
    }

    // spectra-scenario: kotlin-gemini-provider / Map terminal events
    @Test
    fun optionalObjectList_缺少或是null_回傳null() {
        assertNull(reader("{}").optionalObjectList("items"))
        assertNull(reader("""{"items":null}""").optionalObjectList("items"))
    }

    // spectra-scenario: kotlin-gemini-provider / Malformed events
    @Test
    fun optionalObjectList_不是陣列或有不是物件的項目_丟出格式錯誤() {
        val cases = listOf(
            """{"items":{}}""" to "event field items is not an array",
            """{"items":"a"}""" to "event field items is not an array",
            """{"items":["a"]}""" to "event field items has an entry that is not an object",
            """{"items":[{"id":"a"},null]}""" to "event field items has an entry that is not an object",
            """{"items":[{"id":"a"},[]]}""" to "event field items has an entry that is not an object",
        )

        for ((json, expected) in cases) {
            val error = assertFailsWith<LKAIJsonFormatException>(json) { reader(json).optionalObjectList("items") }

            assertEquals(expected, error.detail, json)
        }
    }

    // spectra-scenario: kotlin-gemini-provider / Malformed events
    @Test
    fun optionalObjectList_項目的欄位格式錯誤_說明指出是第幾個項目() {
        val items = reader("""{"items":[{"id":"a"},{"id":1}]}""").optionalObjectList("items").orEmpty()

        val error = assertFailsWith<LKAIJsonFormatException> { items[1].requiredString("id") }

        assertEquals("event.items[1] field id is not a string", error.detail)
    }

    private fun reader(json: String): LKAIJsonObjectReader = LKAIJsonObjectReader.parse(json, path = "event")
}
