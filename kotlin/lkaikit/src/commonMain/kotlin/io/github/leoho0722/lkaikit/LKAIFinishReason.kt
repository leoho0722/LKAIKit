package io.github.leoho0722.lkaikit

/**
 * 一次對話生成結束的原因。
 *
 * 之後可能新增值，App 用 `when` 判斷時請寫 `else`。
 */
public enum class LKAIFinishReason {

    /** 模型把回答完整寫完。 */
    COMPLETED,

    /**
     * 輸出的長度用完了呼叫端設定的上限 [LKAIChatRequest.maxOutputTokens]，回答被截斷；一般調高輸出上限可以解決。
     *
     * OpenAI 與 Gemini 在生成途中塞滿 context window 時也回報這個原因，這時調高輸出上限不一定有用。
     */
    MAX_OUTPUT_TOKENS,

    /**
     * 輸入加輸出塞滿了模型一次能處理的上限（context window），回答被截斷。
     *
     * 調高輸出上限沒用，要縮短對話內容，或換一個上限更大的模型。目前只有 Anthropic 會回報，
     * 其他供應商在生成途中塞滿時是 [MAX_OUTPUT_TOKENS]。
     * 輸入在生成前就超過上限時，服務以錯誤拒絕請求，通常是 [LKAIException.InvalidRequest]，不是這個結束原因。
     */
    CONTEXT_WINDOW_EXCEEDED,
}
