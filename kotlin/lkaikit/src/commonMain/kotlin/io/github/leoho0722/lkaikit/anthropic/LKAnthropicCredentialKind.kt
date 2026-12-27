package io.github.leoho0722.lkaikit.anthropic

/** 請求帶的憑證是哪一種，決定放進哪一個標頭。 */
internal enum class LKAnthropicCredentialKind {

    /** API 金鑰，放進 `x-api-key`。 */
    API_KEY,

    /** access token，放進 `Authorization: Bearer`；服務不接受放在 `x-api-key`。 */
    ACCESS_TOKEN,
}
