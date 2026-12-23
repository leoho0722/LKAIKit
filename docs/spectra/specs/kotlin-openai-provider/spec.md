# kotlin-openai-provider Specification

## Purpose

The kotlin-openai-provider capability defines `LKOpenAIClient` of the Kotlin Multiplatform edition of LKAIKit: how an app creates it with its own API key, Ktor engine and response storage setting, the Responses API request it sends, and how it maps the Responses API stream, refusals, usage and errors onto the kotlin-chat-client contract on every target of the library.

## Requirements

### Requirement: Kotlin OpenAI client construction

The library SHALL provide `LKOpenAIClient(apiKey: String, engine: io.ktor.client.engine.HttpClientEngine, shouldStoreResponses: Boolean = false)` in the package `io.github.leoho0722.lkaikit.openai`, implementing `LKAIChatClient`. The client SHALL use the engine as "Kotlin HTTP exchange" of kotlin-chat-client defines. The library SHALL NOT read the API key from anywhere other than the constructor argument and SHALL NOT persist it.

#### Scenario: Two clients with their own engines

- **GIVEN** two clients created with the API keys `key-a` and `key-b` and two recording engines `A` and `B`
- **WHEN** the stream of one request is collected on each client
- **THEN** engine `A` receives one request whose `Authorization` header is `Bearer key-a`
- **AND** engine `B` receives one request whose `Authorization` header is `Bearer key-b`


<!-- @trace
source: add-kotlin-openai-gemini-providers
updated: 2026-12-23
code:
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiTestEvents.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAITestEvents.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
tests:
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpExchangeTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReaderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin Responses API request

When the stream of a valid request is collected, `LKOpenAIClient` SHALL send a POST request to `https://api.openai.com/v1/responses` with the header `Authorization` set to `Bearer ` followed by the API key and the header `content-type` set to `application/json`. The JSON body SHALL contain `model`, `input` holding one `{"role": <role>, "content": <text>}` object for each message in order with the role `user` or `assistant`, `max_output_tokens` set to `maxOutputTokens`, `stream` set to `true`, `store` as "Kotlin OpenAI response storage setting" defines, `instructions` only when the request has a system prompt, and `reasoning` set to `{"effort": <name>}` only when the request has an effort level. The body SHALL NOT contain `temperature` or `top_p`. The client SHALL send `maxOutputTokens` unchanged, also when it is below the API's documented minimum of 16, and SHALL send the effort level unchanged, also when the model does not accept that level; it SHALL report the API's rejection as "Kotlin OpenAI error mapping" defines.

#### Scenario: Send a request with a system prompt

- **GIVEN** an `LKOpenAIClient` created with the API key `test-key`, a recording engine and no storage setting
- **WHEN** the stream of a request with the model `gpt-6-luna`, the system prompt `Be brief.`, `maxOutputTokens` 1024 and one user message `Hi` is collected
- **THEN** the recorded request is a POST to `https://api.openai.com/v1/responses`
- **AND** its headers include `Authorization: Bearer test-key` and `content-type: application/json`
- **AND** its body, compared as a JSON value, equals `{"model":"gpt-6-luna","instructions":"Be brief.","input":[{"role":"user","content":"Hi"}],"max_output_tokens":1024,"stream":true,"store":false}`

#### Scenario: Omit optional fields

- **GIVEN** an `LKOpenAIClient` created with a recording engine
- **WHEN** the stream of a request without a system prompt and without an effort level, with the user message `Hi`, the assistant message `Hello!`, the user message `How are you?` and `maxOutputTokens` 8, is collected
- **THEN** the recorded body has no `instructions` and no `reasoning` key
- **AND** its `input` equals `[{"role":"user","content":"Hi"},{"role":"assistant","content":"Hello!"},{"role":"user","content":"How are you?"}]`
- **AND** its `max_output_tokens` is 8

#### Scenario: Send the effort level

- **GIVEN** an `LKOpenAIClient` created with a recording engine
- **WHEN** the stream of a request with an effort level is collected
- **THEN** the recorded body has `reasoning` equal to the value listed for that level

##### Example: effort levels

| Effort level | `reasoning` |
| ------------ | ----------- |
| `NO_REASONING` | `{"effort":"none"}` |
| `MINIMAL` | `{"effort":"minimal"}` |
| `LOW` | `{"effort":"low"}` |
| `MEDIUM` | `{"effort":"medium"}` |
| `HIGH` | `{"effort":"high"}` |
| `XHIGH` | `{"effort":"xhigh"}` |
| `MAX` | `{"effort":"max"}` |

#### Scenario: Report an effort level the API rejects

- **GIVEN** an `LKOpenAIClient` whose engine answers with status 400 and the body `{"error":{"code":"unsupported_value","message":"Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model.","param":"reasoning.effort","type":"invalid_request_error"}}`
- **WHEN** the stream of a request with the model `gpt-6-luna` and the effort level `MINIMAL` is collected
- **THEN** the collection fails with `LKAIException.InvalidRequest` whose `developerMessage` is `Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model.`


<!-- @trace
source: add-kotlin-openai-gemini-providers
updated: 2026-12-23
code:
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiTestEvents.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAITestEvents.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
tests:
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpExchangeTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReaderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin OpenAI response storage setting

`LKOpenAIClient` SHALL keep response storage disabled unless the app passes `shouldStoreResponses = true` when it creates the client. The body of every request SHALL carry `store` with the value of that setting.

#### Scenario: Send the storage setting

- **GIVEN** an `LKOpenAIClient` created with the storage setting listed
- **WHEN** the stream of a request is collected
- **THEN** the `store` field of the recorded body is the value listed

##### Example: storage settings

| `shouldStoreResponses` | `store` |
| ---------------------- | ------- |
| not passed | `false` |
| `false` | `false` |
| `true` | `true` |


<!-- @trace
source: add-kotlin-openai-gemini-providers
updated: 2026-12-23
code:
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiTestEvents.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAITestEvents.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
tests:
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpExchangeTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReaderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin OpenAI stream parsing

`LKOpenAIClient` SHALL read the events of the stream as "Kotlin event stream decoding" of kotlin-chat-client defines, SHALL identify each event by the `type` field of the JSON data and SHALL ignore the SSE event name. It SHALL emit the `delta` of each `response.output_text.delta` event as one `TextDelta`, in arrival order. `response.refusal.delta` and `response.refusal.done` events SHALL produce no event. Event types that this capability does not name, such as `response.created`, `response.in_progress`, `response.reasoning_summary_text.delta` and `response.output_text.done`, and types the client does not know SHALL produce no event.

An event whose data is not a JSON object, has no string `type`, or whose recognized type lacks a required field or has a field of the wrong JSON type SHALL fail the collection at that event with `LKAIException.InvalidResponse` whose `reason` starts with `Malformed stream event`. The required fields are the string `delta` of `response.output_text.delta` and `response.refusal.delta`, the string `refusal` of `response.refusal.done`, and the object `response` of `response.completed`, `response.incomplete` and `response.failed`. In that `response` object, the client SHALL read `model` and `usage` only in `response.completed` and `response.incomplete`, `incomplete_details` only in `response.incomplete`, and `error` only in `response.failed`; a field that is `null` or omitted counts as absent, and a field that the client does not read SHALL NOT affect the outcome. The client SHALL read these fields before it decides the outcome of the event, so a field of the wrong JSON type fails the collection as malformed also when the stream has delivered a refusal.

#### Scenario: Skip lifecycle and reasoning events

- **GIVEN** the stream events, in order: `response.created`; `response.in_progress`; `response.output_item.added`; `response.reasoning_summary_text.delta` with delta `Thinking`; `response.output_text.delta` with delta `Hel`; `response.output_text.delta` with delta `lo`; `response.output_text.done`; `response.completed`
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`, `TextDelta("lo")` and a `Finished` whose finish reason is `COMPLETED`

#### Scenario: Malformed events

- **GIVEN** a stream whose first event has the data listed, followed by a `response.output_text.delta` event with delta `Hel` and a `response.completed` event
- **WHEN** the stream is collected
- **THEN** the collection fails with `LKAIException.InvalidResponse` whose `reason` starts with `Malformed stream event`
- **AND** the collector receives no event

##### Example: malformed data

| Event data | Why it is malformed |
| ---------- | ------------------- |
| `not json` | not JSON |
| `[]` | not a JSON object |
| `{"delta":"Hel"}` | no `type` |
| `{"type":"response.output_text.delta"}` | no `delta` |
| `{"type":"response.output_text.delta","delta":5}` | `delta` is a number |
| `{"type":"response.refusal.delta"}` | no `delta` |
| `{"type":"response.refusal.done"}` | no `refusal` |
| `{"type":"response.completed"}` | no `response` |
| `{"type":"response.completed","response":{"model":5}}` | `model` is a number |
| `{"type":"response.completed","response":{"usage":{"input_tokens":"12","output_tokens":5}}}` | a usage count that is a string |
| `{"type":"response.incomplete","response":{"incomplete_details":"max_output_tokens"}}` | `incomplete_details` is a string |
| `{"type":"response.failed","response":{"error":"server_error"}}` | `error` is a string |

#### Scenario: Ignore response fields that the event does not use

- **GIVEN** a stream whose only event has the data listed
- **WHEN** the stream is collected
- **THEN** the outcome is as listed

##### Example: fields that are not read

| Event data | Outcome |
| ---------- | ------- |
| `{"type":"response.completed","response":{"error":"none","incomplete_details":"none"}}` | `Finished` with `COMPLETED` |
| `{"type":"response.incomplete","response":{"error":"none","incomplete_details":{"reason":"max_output_tokens"}}}` | `Finished` with `MAX_OUTPUT_TOKENS` |
| `{"type":"response.failed","response":{"model":5,"usage":"none","incomplete_details":"none","error":{"code":"server_error","message":"Failed."}}}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |


<!-- @trace
source: add-kotlin-openai-gemini-providers
updated: 2026-12-23
code:
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiTestEvents.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAITestEvents.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
tests:
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpExchangeTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReaderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin OpenAI finish and refusal mapping

`LKOpenAIClient` SHALL end the stream at the first `response.completed`, `response.incomplete`, `response.failed` or `error` event and SHALL NOT act on any event after it. The refusal text of a stream SHALL be the `delta` values of its `response.refusal.delta` events joined in arrival order, or, when that joined text is empty, the `refusal` values of its `response.refusal.done` events joined in arrival order. When the refusal text is not empty, a `response.completed` or `response.incomplete` event SHALL fail the collection with `LKAIException.Refused` whose `detail` is the refusal text. Otherwise `response.completed` SHALL emit a `Finished` event with the finish reason `COMPLETED`, and `response.incomplete` SHALL be mapped by `response.incomplete_details.reason` as listed. The Responses API reports an answer that fills the context window with the same reason `max_output_tokens`, so the client SHALL NOT report `CONTEXT_WINDOW_EXCEEDED`.

| `incomplete_details.reason` | Outcome |
| --------------------------- | ------- |
| `max_output_tokens` | `Finished` with `MAX_OUTPUT_TOKENS` |
| `content_filter` | `Refused` with `detail` `content_filter` |
| absent | `InvalidResponse` with `reason` `The response was incomplete without a reason` |
| any other value | `InvalidResponse` with `reason` `Unexpected incomplete reason: <value>` |

#### Scenario: Map terminal events

- **GIVEN** a stream that delivers the text delta `Hel`, then the refusal events listed, then the terminal event listed, and then a `response.completed` event
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")` and then the outcome listed

##### Example: terminal events

| Refusal events | First terminal event | Outcome |
| -------------- | -------------------- | ------- |
| none | `response.completed` | `Finished` with `COMPLETED` |
| `response.refusal.delta` `I'm sorry,` and ` I can't help with that.` | `response.completed` | `Refused` with `detail` `I'm sorry, I can't help with that.` |
| `response.refusal.done` with refusal `I can't help with that.` | `response.completed` | `Refused` with `detail` `I can't help with that.` |
| `response.refusal.delta` with an empty delta and `response.refusal.done` with refusal `I can't help with that.` | `response.completed` | `Refused` with `detail` `I can't help with that.` |
| `response.refusal.delta` `I'm sorry` | `response.incomplete` with reason `max_output_tokens` | `Refused` with `detail` `I'm sorry` |
| `response.refusal.delta` `I'm sorry` | `response.completed` whose `usage` is the string `none` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| none | `response.incomplete` with reason `max_output_tokens` | `Finished` with `MAX_OUTPUT_TOKENS` |
| none | `response.incomplete` with reason `content_filter` | `Refused` with `detail` `content_filter` |
| none | `response.incomplete` with reason `max_messages` | `InvalidResponse` with `reason` `Unexpected incomplete reason: max_messages` |
| none | `response.incomplete` without `incomplete_details` | `InvalidResponse` with `reason` `The response was incomplete without a reason` |


<!-- @trace
source: add-kotlin-openai-gemini-providers
updated: 2026-12-23
code:
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiTestEvents.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAITestEvents.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
tests:
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpExchangeTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReaderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin OpenAI responding model

`LKOpenAIClient` SHALL report as the responding model of the `Finished` event the `model` of the `response` object in the event that ends the stream, and `null` when that object has no `model`.

#### Scenario: Report the model of the finished response

- **GIVEN** a stream for a request with the model `gpt-6-luna` whose `response.completed` event has the `response` listed
- **WHEN** the stream is collected to the `Finished` event
- **THEN** its responding model is the value listed

##### Example: responding models

| `response` | Responding model |
| ---------- | ---------------- |
| `{"model":"gpt-6-luna-2026-09-01"}` | `gpt-6-luna-2026-09-01` |
| `{}` | `null` |


<!-- @trace
source: add-kotlin-openai-gemini-providers
updated: 2026-12-23
code:
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiTestEvents.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAITestEvents.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
tests:
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpExchangeTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReaderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin OpenAI usage mapping

`LKOpenAIClient` SHALL report the usage of the `Finished` event from the `response.usage` of the event that ends the stream: `inputTokens` equal to `input_tokens`, `cachedInputTokens` equal to `input_tokens_details.cached_tokens`, `outputTokens` equal to `output_tokens`, and `reasoningOutputTokens` equal to `output_tokens_details.reasoning_tokens`. A detail that is not reported SHALL leave its count `null`. When `usage` is `null` or omitted, or has no `input_tokens` or no `output_tokens`, the `Finished` event SHALL carry no usage.

#### Scenario: Map the usage of the finished response

- **GIVEN** a stream whose `response.completed` event has a `response` with the `usage` listed
- **WHEN** the stream is collected to the `Finished` event
- **THEN** its usage is as listed

##### Example: usage values

| `usage` | Usage of `Finished` |
| ------- | ------------------- |
| `{"input_tokens":120,"input_tokens_details":{"cached_tokens":100},"output_tokens":45,"output_tokens_details":{"reasoning_tokens":30},"total_tokens":165}` | input 120, cached 100, output 45, reasoning 30 |
| `{"input_tokens":12,"input_tokens_details":{"cached_tokens":0},"output_tokens":5,"output_tokens_details":{"reasoning_tokens":0},"total_tokens":17}` | input 12, cached 0, output 5, reasoning 0 |
| `{"input_tokens":12,"output_tokens":5,"total_tokens":17}` | input 12, cached `null`, output 5, reasoning `null` |
| `null` | no usage |
| `{"output_tokens":5}` | no usage |
| `{"input_tokens":12}` | no usage |


<!-- @trace
source: add-kotlin-openai-gemini-providers
updated: 2026-12-23
code:
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiTestEvents.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAITestEvents.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
tests:
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpExchangeTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReaderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin OpenAI error mapping

In this requirement, the policy codes are `cyber_policy`, `bio_policy` and `misalignment_policy_violation`, and the quota codes are `insufficient_quota`, `billing_hard_limit_reached`, `credit_balance_exhausted`, `organization_spend_limit_exceeded`, `project_spend_limit_exceeded`, `organization_usage_limit_exceeded` and `api_key_spend_limit_exceeded`.

For a response whose status code is outside 200 to 299, `LKOpenAIClient` SHALL classify the body that "Kotlin HTTP exchange" of kotlin-chat-client reads by the first rule that matches:

1. A body that is not a JSON object with an `error` object whose `message`, `type` and `code` are each a string, `null` or omitted follows the default HTTP status classification of kotlin-chat-client.
2. A policy code in `error.code` is `Refused` whose `detail` is the code.
3. A quota code in `error.code`, or `error.type` equal to `insufficient_quota`, is `QuotaExceeded`.
4. A status code that the default HTTP status classification reports as `InvalidRequest` is `InvalidRequest` whose `developerMessage` is `error.message`.
5. Every other response follows the default HTTP status classification.

The data of an `error` event has one of two formats: an `error` object that holds `type`, `code` and `message`, or, when `error` is `null` or omitted, `code` and `message` at the top level. The API reference documents only the second format, but the API also sends the first. When `error` is an object, the client SHALL NOT read `code` and `message` at the top level. The error of an `error` event and the `response.error` of a `response.failed` event SHALL be classified by `code` as listed, with no retry delay, except that an `error` object of an `error` event whose `type` is `insufficient_quota` and whose `code` is not a policy code SHALL be `QuotaExceeded`. A `response.failed` event without `response.error` SHALL be classified as an error without a code. An event is malformed as "Kotlin OpenAI stream parsing" defines when its `code` or `message` is present and is neither a string nor `null`, or when it is an `error` event whose `error` is present and is neither an object nor `null`, or whose `error.type` is present and is neither a string nor `null`. The client SHALL NOT read the top-level `type` of an `error` event or the `type` of `response.error` as the type of the error.

| `code` | Kind |
| ------ | ---- |
| a policy code | `Refused` with `detail` = the code |
| a quota code | `QuotaExceeded` |
| `rate_limit_exceeded`, `slow_down` | `RateLimited` |
| `server_is_overloaded` | `ServiceUnavailable` with `statusCode` 503 |
| `server_error`, `vector_store_timeout` | `ServiceUnavailable` with `statusCode` 500 |
| `invalid_prompt`, `data_residency_mismatch`, `context_length_exceeded` | `InvalidRequest` with `developerMessage` = `message` |
| any other value, or absent | as "Kotlin unrecognized stream errors" of kotlin-chat-client defines, with `code` as the error code |

#### Scenario: Classify HTTP error responses

- **GIVEN** an engine that answers with the status, body and header listed
- **WHEN** the stream is collected
- **THEN** the collection fails with the kind listed

##### Example: error responses

| Status | `error` object, or the whole body where the row says so | Header | Kind |
| ------ | ------------------------------------------------------- | ------ | ---- |
| 401 | `{"message":"Incorrect API key provided.","type":"invalid_request_error","code":"invalid_api_key"}` | none | `InvalidApiKey` |
| 402 | `{"message":"Payment required.","type":"invalid_request_error","code":null}` | none | `QuotaExceeded` |
| 403 | `{"message":"Country, region, or territory not supported","type":"request_forbidden","code":"unsupported_country_region_territory"}` | none | `PermissionDenied` |
| 403 | `{"message":"This request was stopped by misalignment monitoring.","type":"invalid_request_error","code":"misalignment_policy_violation"}` | none | `Refused` with `detail` `misalignment_policy_violation` |
| 400 | `{"message":"This request was flagged as potentially suspicious.","type":"invalid_request_error","code":"cyber_policy"}` | none | `Refused` with `detail` `cyber_policy` |
| 429 | `{"message":"Rate limit reached for requests","type":"requests","code":"rate_limit_exceeded"}` | `retry-after: 20` | `RateLimited` with `retryAfter` 20 seconds |
| 429 | `{"message":"Please slow down.","type":"rate_limit_error","code":"slow_down"}` | none | `RateLimited` with `retryAfter` `null` |
| 429 | `{"message":"You exceeded your current quota.","type":"insufficient_quota","code":"insufficient_quota"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Your credit balance is exhausted.","type":"requests","code":"credit_balance_exhausted"}` | `retry-after: 20` | `QuotaExceeded` |
| 429 | `{"message":"Organization spend limit exceeded.","type":"requests","code":"organization_spend_limit_exceeded"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Project spend limit exceeded.","type":"requests","code":"project_spend_limit_exceeded"}` | none | `QuotaExceeded` |
| 429 | `{"message":"API key spend limit exceeded.","type":"requests","code":"api_key_spend_limit_exceeded"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Organization usage limit exceeded.","type":"requests","code":"organization_usage_limit_exceeded"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Billing hard limit reached.","type":"requests","code":"billing_hard_limit_reached"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Quota exhausted.","type":"insufficient_quota","code":null}` | none | `QuotaExceeded` |
| 429 | `{"type":"insufficient_quota","code":"insufficient_quota"}` | none | `QuotaExceeded` |
| 400 | `{"message":"Your input exceeds the context window of this model.","type":"invalid_request_error","code":null}` | none | `InvalidRequest` with `developerMessage` `Your input exceeds the context window of this model.` |
| 404 | `{"message":"The model 'gpt-0' does not exist.","type":"invalid_request_error","code":"model_not_found"}` | none | `InvalidRequest` with `developerMessage` `The model 'gpt-0' does not exist.` |
| 422 | `{"message":"Unprocessable input.","type":"invalid_request_error","code":null}` | none | `InvalidRequest` with `developerMessage` `Unprocessable input.` |
| 400 | `{}` | none | `InvalidRequest` with `developerMessage` `null` |
| 400 | `{"message":"Bad request","type":"invalid_request_error","code":400}` | none | `InvalidRequest` with `developerMessage` `null` |
| 503 | `{"message":"Model temporarily overloaded","type":"service_unavailable_error","code":"server_is_overloaded"}` | `retry-after: 5` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` 5 seconds |
| 500 | `{"message":"The server had an error while processing your request.","type":"server_error","code":null}` | none | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| 502 | the whole body is `not json` | none | `ServiceUnavailable` with `statusCode` 502 and `retryAfter` `null` |

#### Scenario: Error event in the middle of a stream

- **GIVEN** a stream that delivers the text delta `Hel`, then an `error` event with the `code` and `message` listed, and then a `response.completed` event
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`
- **AND** the collection then fails as listed

##### Example: error events

| `code` | `message` | Failure |
| ------ | --------- | ------- |
| `rate_limit_exceeded` | `Rate limit reached.` | `RateLimited` with `retryAfter` `null` |
| `slow_down` | `Please slow down.` | `RateLimited` with `retryAfter` `null` |
| `insufficient_quota` | `You exceeded your current quota.` | `QuotaExceeded` |
| `api_key_spend_limit_exceeded` | `API key spend limit exceeded.` | `QuotaExceeded` |
| `server_is_overloaded` | `Model temporarily overloaded` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` `null` |
| `server_error` | `The model failed to generate a response.` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `vector_store_timeout` | `Vector store timed out.` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `cyber_policy` | `Request flagged.` | `Refused` with `detail` `cyber_policy` |
| `bio_policy` | `Request blocked.` | `Refused` with `detail` `bio_policy` |
| `misalignment_policy_violation` | `Request stopped.` | `Refused` with `detail` `misalignment_policy_violation` |
| `invalid_prompt` | `Invalid prompt.` | `InvalidRequest` with `developerMessage` `Invalid prompt.` |
| `data_residency_mismatch` | `Data residency mismatch.` | `InvalidRequest` with `developerMessage` `Data residency mismatch.` |
| `new_unknown_code` | `Something went wrong.` | `InvalidResponse` with `reason` `Unrecognized stream error code new_unknown_code: Something went wrong.` |
| `null` | `Something went wrong.` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| absent | absent | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| the number `500` | `Something went wrong.` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |

#### Scenario: Error event with a nested error object

- **GIVEN** a stream that delivers the text delta `Hel` and then an event with the data listed
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`
- **AND** the collection then fails as listed

##### Example: nested error events

| Event data | Failure |
| ---------- | ------- |
| `{"type":"error","error":{"type":"insufficient_quota","code":"credit_balance_exhausted","message":"You have no credits remaining.","param":null}}` | `QuotaExceeded` |
| `{"type":"error","error":{"type":"insufficient_quota","code":null,"message":"You exceeded your current quota."}}` | `QuotaExceeded` |
| `{"type":"error","error":{"type":"invalid_request_error","code":"cyber_policy","message":"Request flagged."}}` | `Refused` with `detail` `cyber_policy` |
| `{"type":"error","error":{"type":"insufficient_quota","code":"bio_policy","message":"Request blocked."}}` | `Refused` with `detail` `bio_policy` |
| `{"type":"error","error":{"type":"server_error","code":null,"message":"Sorry, something went wrong.","param":null}}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"type":"error","error":{"type":"new_type","code":"new_unknown_code","message":"Something went wrong."}}` | `InvalidResponse` with `reason` `Unrecognized stream error code new_unknown_code: Something went wrong.` |
| `{"type":"error","error":{"type":"invalid_request_error","code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}}` | `InvalidRequest` with `developerMessage` `Your input exceeds the context window of this model.` |
| `{"type":"error","error":{}}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"type":"error","code":5,"message":5,"error":{"code":"server_is_overloaded"}}` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` `null` |
| `{"type":"error","error":null,"code":"insufficient_quota","message":"You exceeded your current quota."}` | `QuotaExceeded` |
| `{"type":"error","error":"server_error"}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| `{"type":"error","error":{"type":5,"code":"server_error"}}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| `{"type":"error","error":{"type":"server_error","code":500}}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |

#### Scenario: Failed response in the middle of a stream

- **GIVEN** a stream that delivers the text delta `Hel` and then a `response.failed` event with the `response.error` listed
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`
- **AND** the collection then fails as listed

##### Example: failed responses

| `response.error` | Failure |
| ---------------- | ------- |
| `{"code":"rate_limit_exceeded","message":"Rate limit reached."}` | `RateLimited` with `retryAfter` `null` |
| `{"code":"server_error","message":"The model failed to generate a response."}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"code":"bio_policy","message":"Request blocked."}` | `Refused` with `detail` `bio_policy` |
| `{"code":"invalid_prompt","message":"Invalid prompt."}` | `InvalidRequest` with `developerMessage` `Invalid prompt.` |
| `{"code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}` | `InvalidRequest` with `developerMessage` `Your input exceeds the context window of this model.` |
| `{"code":"new_unknown_code"}` | `InvalidResponse` with `reason` `Unrecognized stream error code new_unknown_code: no message` |
| absent | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |


<!-- @trace
source: add-kotlin-openai-gemini-providers
updated: 2026-12-23
code:
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiTestEvents.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAITestEvents.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
tests:
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpExchangeTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReaderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin OpenAI API key secrecy

The API key SHALL appear only in the `Authorization` header of the requests that the client sends. `toString()` of `LKOpenAIClient` SHALL be `LKOpenAIClient(shouldStoreResponses=<value>)`, and the request URL SHALL have no query string.

After the request passes the checks of "Kotlin chat request content" and before the engine receives anything, the client SHALL check that every character of the API key is a visible ASCII character, U+0021 through U+007E. When any character is outside that range, the collection SHALL fail with `LKAIException.InvalidApiKey` whose `cause` is `null`, and the engine SHALL receive no request, because HTTP libraries put an invalid header value into the message of the exception they throw. An empty key passes this check and is rejected by the service.

#### Scenario: Describe a configured client and its errors

- **GIVEN** an `LKOpenAIClient` created with the API key `sk-proj-secret-123` and an engine that answers with status 401 and an `error.message` of `Incorrect API key provided: sk-proj-secret-123.`
- **WHEN** `toString()` of the client is read and the stream is collected
- **THEN** `toString()` is `LKOpenAIClient(shouldStoreResponses=false)`
- **AND** the `message` and `toString()` of the thrown `LKAIException` do not contain `sk-proj-secret-123`
- **AND** the recorded request URL is `https://api.openai.com/v1/responses` with no query string

#### Scenario: Reject an API key that is not visible ASCII

- **GIVEN** an `LKOpenAIClient` created with an API key from the table below and an engine that records every request
- **WHEN** the stream of a valid request is collected
- **THEN** the collection fails with `LKAIException.InvalidApiKey` whose `cause` is `null`
- **AND** the engine receives no request

##### Example: API keys outside visible ASCII

| API key | Character outside U+0021 through U+007E |
| ------- | --------------------------------------- |
| `sk-proj-key` followed by LF | U+000A |
| one space followed by `sk-proj-key` | U+0020 |
| `sk-proj-key` followed by U+00A0 | U+00A0 |

#### Scenario: Validate the request before the API key

- **GIVEN** an `LKOpenAIClient` created with the API key `sk-proj-key` followed by a line feed and an engine that records every request
- **WHEN** the stream of a request whose `model` is the empty string is collected
- **THEN** the collection fails with `LKAIException.InvalidRequest` whose `developerMessage` is `model must not be empty`
- **AND** the engine receives no request

<!-- @trace
source: add-kotlin-openai-gemini-providers
updated: 2026-12-23
code:
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiStreamState.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiTestEvents.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAITestEvents.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
tests:
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpExchangeTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReaderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientStreamTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIPackageDependencyJvmTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->