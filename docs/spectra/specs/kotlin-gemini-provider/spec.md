# kotlin-gemini-provider Specification

## Purpose

The kotlin-gemini-provider capability defines `LKGeminiClient` of the Kotlin Multiplatform edition of LKAIKit: how an app creates it with its own API key, Ktor engine and response storage setting, the Interactions API `v1` request it sends, and how it maps the Interactions API stream, interaction status, usage and errors onto the kotlin-chat-client contract on every target of the library.

## Requirements

### Requirement: Kotlin Gemini client construction

The library SHALL provide `LKGeminiClient(apiKey: String, engine: io.ktor.client.engine.HttpClientEngine, shouldStoreResponses: Boolean = false)` in the package `io.github.leoho0722.lkaikit.gemini`, implementing `LKAIChatClient`. The client SHALL use the engine as "Kotlin HTTP exchange" of kotlin-chat-client defines. The library SHALL NOT read the API key from anywhere other than the constructor argument and SHALL NOT persist it.

#### Scenario: Two clients with their own engines

- **GIVEN** two clients created with the API keys `key-a` and `key-b` and two recording engines `A` and `B`
- **WHEN** the stream of one request is collected on each client
- **THEN** engine `A` receives one request whose `x-goog-api-key` header is `key-a`
- **AND** engine `B` receives one request whose `x-goog-api-key` header is `key-b`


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
### Requirement: Kotlin Interactions API request

When the stream of a valid request is collected, `LKGeminiClient` SHALL send a POST request to `https://generativelanguage.googleapis.com/v1/interactions` with the header `x-goog-api-key` set to the API key and the header `content-type` set to `application/json`. The JSON body SHALL contain `model`, `input` holding one step for each message in order, `generation_config`, `stream` set to `true`, `store` as "Kotlin Gemini response storage setting" defines, and `system_instruction` set to the system prompt only when the request has a system prompt. Each step SHALL be `{"type": <type>, "content": [{"type": "text", "text": <text>}]}`, whose type is `user_input` for a message of the role `USER` and `model_output` for a message of the role `ASSISTANT`. `generation_config` SHALL hold `max_output_tokens` set to `maxOutputTokens`, `thinking_level` set to the name of the effort level only when the request has one, and no other field. The body SHALL NOT contain `temperature`, `top_p`, `top_k` or `thinking_budget`. The client SHALL send the effort level unchanged, also when the API or the model does not accept that level, and SHALL report the API's rejection as "Kotlin Gemini error mapping" defines.

#### Scenario: Send a request with a system prompt

- **GIVEN** an `LKGeminiClient` created with the API key `test-key`, a recording engine and no storage setting
- **WHEN** the stream of a request with the model `gemini-3.5-flash-lite`, the system prompt `Be brief.`, `maxOutputTokens` 1024 and one user message `Hi` is collected
- **THEN** the recorded request is a POST to `https://generativelanguage.googleapis.com/v1/interactions`
- **AND** its headers include `x-goog-api-key: test-key` and `content-type: application/json`
- **AND** its body, compared as a JSON value, equals `{"model":"gemini-3.5-flash-lite","system_instruction":"Be brief.","input":[{"type":"user_input","content":[{"type":"text","text":"Hi"}]}],"generation_config":{"max_output_tokens":1024},"stream":true,"store":false}`

#### Scenario: Omit optional fields

- **GIVEN** an `LKGeminiClient` created with a recording engine
- **WHEN** the stream of a request without a system prompt and without an effort level, with the user message `Hi`, the assistant message `Hello!`, the user message `How are you?` and `maxOutputTokens` 1024, is collected
- **THEN** the recorded body has no `system_instruction` key
- **AND** its `generation_config` equals `{"max_output_tokens":1024}`
- **AND** its `input` equals `[{"type":"user_input","content":[{"type":"text","text":"Hi"}]},{"type":"model_output","content":[{"type":"text","text":"Hello!"}]},{"type":"user_input","content":[{"type":"text","text":"How are you?"}]}]`

#### Scenario: Send the effort level

- **GIVEN** an `LKGeminiClient` created with a recording engine
- **WHEN** the stream of a request with `maxOutputTokens` 1024 and an effort level is collected
- **THEN** the recorded body has `generation_config` equal to the value listed for that level

##### Example: effort levels

| Effort level | `generation_config` |
| ------------ | ------------------- |
| `NO_REASONING` | `{"max_output_tokens":1024,"thinking_level":"none"}` |
| `MINIMAL` | `{"max_output_tokens":1024,"thinking_level":"minimal"}` |
| `LOW` | `{"max_output_tokens":1024,"thinking_level":"low"}` |
| `MEDIUM` | `{"max_output_tokens":1024,"thinking_level":"medium"}` |
| `HIGH` | `{"max_output_tokens":1024,"thinking_level":"high"}` |
| `XHIGH` | `{"max_output_tokens":1024,"thinking_level":"xhigh"}` |
| `MAX` | `{"max_output_tokens":1024,"thinking_level":"max"}` |

#### Scenario: Report an effort level the API rejects

- **GIVEN** an `LKGeminiClient` whose engine answers with status 400 and the body `{"error":{"message":"The value 'none' is not supported for 'generation_config.thinking_level'.","code":"invalid_request"}}`
- **WHEN** the stream of a request with the effort level `NO_REASONING` is collected
- **THEN** the collection fails with `LKAIException.InvalidRequest` whose `developerMessage` is `The value 'none' is not supported for 'generation_config.thinking_level'.`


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
### Requirement: Kotlin Gemini response storage setting

`LKGeminiClient` SHALL keep response storage disabled unless the app passes `shouldStoreResponses = true` when it creates the client. The body of every request SHALL carry `store` with the value of that setting.

#### Scenario: Send the storage setting

- **GIVEN** an `LKGeminiClient` created with the storage setting listed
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
### Requirement: Kotlin Gemini stream parsing

`LKGeminiClient` SHALL read the events of the stream as "Kotlin event stream decoding" of kotlin-chat-client defines, SHALL identify each event by the `event_type` field of the JSON data and SHALL ignore the SSE event name. It SHALL emit only the text of `model_output` steps, in arrival order:

- A `step.start` event records the `step.type` of the step at its `index`, replacing the type recorded before for that `index`. When the type is `model_output`, each entry of `step.content` whose `type` is `text` SHALL be emitted as one `TextDelta` carrying its `text`, in order.
- A `step.delta` event whose `delta.type` is `text` SHALL be emitted as one `TextDelta` carrying `delta.text` when the type recorded for its `index` is `model_output`.

Every other event SHALL produce no event, including a `step.delta` whose `index` has no recorded type, `step.stop`, `interaction.created`, `interaction.status_update` and types the client does not know.

An event whose data is not a JSON object, has no string `event_type`, or whose recognized type lacks a required field or has a field of the wrong JSON type SHALL fail the collection at that event with `LKAIException.InvalidResponse` whose `reason` starts with `Malformed stream event`. A field that is `null` or omitted counts as absent. The required fields are the integer `index` and the string `step.type` of `step.start`; the string `type` of each entry of the `content` of a `model_output` step, and the string `text` of each such entry whose type is `text`; the integer `index` and the string `delta.type` of `step.delta`; the string `delta.text` of a `step.delta` whose `delta.type` is `text`, whatever the type recorded for its `index`; the object `interaction` of `interaction.completed`; and the object `error` of `error`. The client SHALL NOT read the `content` of a step of any type other than `model_output` or the `text` of an entry or delta of any type other than `text`, and a field that the client does not read SHALL NOT affect the outcome.

#### Scenario: Skip lifecycle and thought events

- **GIVEN** the stream events, in order: `interaction.created`; `interaction.status_update` with status `in_progress`; `step.start` at index 0 with type `thought`; `step.delta` at index 0 with delta type `thought_signature`; `step.delta` at index 0 with delta type `text` and text `Thinking`; `step.stop` at index 0; `step.start` at index 1 with type `model_output`; `step.delta` at index 1 with delta type `text` and text `Hel`; `step.delta` at index 1 with delta type `text` and text `lo`; `step.stop` at index 1; `step.start` at index 2 with type `google_search_call` and content `{"queries":["sky colour"]}`; `step.delta` at index 2 with delta type `google_search_result` and text `{"items":[]}`; `step.stop` at index 2; `step.delta` at index 5 with delta type `text` and text `Orphan`; `interaction.completed` with status `completed`
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`, `TextDelta("lo")` and a `Finished` whose finish reason is `COMPLETED`

#### Scenario: Deliver text carried by the start of a model output step

- **GIVEN** the stream events, in order: `step.start` at index 0 with type `thought` and summary `[{"type":"text","text":"Thinking"}]`; `step.stop` at index 0; `step.start` at index 1 with type `model_output` and content `[{"type":"text","text":"Hel"},{"type":"image","data":"aGk="}]`; `step.delta` at index 1 with delta type `text` and text `lo`; `step.stop` at index 1; `interaction.completed` with status `completed`
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`, `TextDelta("lo")` and a `Finished` whose finish reason is `COMPLETED`

#### Scenario: An index started again with another step type

- **GIVEN** the stream events, in order: `step.start` at index 0 with type `model_output`; `step.delta` at index 0 with delta type `text` and text `Hel`; `step.start` at index 0 with type `thought`; `step.delta` at index 0 with delta type `text` and text `Thinking`; `interaction.completed` with status `completed`
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")` and a `Finished` whose finish reason is `COMPLETED`

#### Scenario: Malformed events

- **GIVEN** a stream that delivers a `step.start` at index 1 with type `model_output`, then an event with the data listed, then a `step.delta` at index 1 with delta type `text` and text `Hel`, and then an `interaction.completed` event with status `completed`
- **WHEN** the stream is collected
- **THEN** the collection fails with `LKAIException.InvalidResponse` whose `reason` starts with `Malformed stream event`
- **AND** the collector receives no event

##### Example: malformed data

| Event data | Why it is malformed |
| ---------- | ------------------- |
| `not json` | not JSON |
| `[]` | not a JSON object |
| `{"index":2,"step":{"type":"model_output"}}` | no `event_type` |
| `{"event_type":"step.start","step":{"type":"model_output"}}` | no `index` |
| `{"event_type":"step.start","index":"2","step":{"type":"model_output"}}` | `index` is a string |
| `{"event_type":"step.start","index":2,"step":{}}` | no `step.type` |
| `{"event_type":"step.start","index":2,"step":{"type":"model_output","content":[{"type":"text"}]}}` | no `text` in an entry of type `text` |
| `{"event_type":"step.start","index":2,"step":{"type":"model_output","content":"Hel"}}` | `content` is not an array |
| `{"event_type":"step.start","index":2,"step":{"type":"model_output","content":["Hel"]}}` | an entry of `content` is not an object |
| `{"event_type":"step.start","index":2,"step":{"type":"model_output","content":[{"text":"Hel"}]}}` | no `type` in an entry of `content` |
| `{"event_type":"step.delta","delta":{"type":"text","text":"x"}}` | no `index` |
| `{"event_type":"step.delta","index":1,"delta":{"text":"x"}}` | no `delta.type` |
| `{"event_type":"step.delta","index":1,"delta":{"type":"text"}}` | no `delta.text` |
| `{"event_type":"step.delta","index":3,"delta":{"type":"text","text":5}}` | `delta.text` is a number, at an index with no recorded type |
| `{"event_type":"step.delta","index":3,"delta":{"type":"text","text":null}}` | `delta.text` is `null`, at an index with no recorded type |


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
### Requirement: Kotlin Gemini finish mapping

`LKGeminiClient` SHALL end the stream at the first `interaction.completed` or `error` event and SHALL NOT act on any event after it. An `interaction.completed` event SHALL be mapped by the `status` of its `interaction` as listed. In that `interaction` object, the client SHALL read `model` and `usage` only when the status is `completed` or `incomplete`, and `errors` only when the status is `failed`. `errors` SHALL be an array of objects when present, and the `code` and `message` of its first entry SHALL each be a string, `null` or omitted; any other shape is malformed as "Kotlin Gemini stream parsing" defines. The Interactions API reports an answer that fills the context window with the same status `incomplete`, so the client SHALL NOT report `CONTEXT_WINDOW_EXCEEDED`.

| `status` | Outcome |
| -------- | ------- |
| `completed` | `Finished` with `COMPLETED` |
| `incomplete` | `Finished` with `MAX_OUTPUT_TOKENS` |
| `failed` | the first entry of `errors`, classified as the `error` object of an `error` event is; an error without a code when `errors` is absent, `null` or empty |
| absent | `InvalidResponse` with `reason` `The interaction completed without a status` |
| any other value | `InvalidResponse` with `reason` `Unexpected interaction status: <value>` |

#### Scenario: Map terminal events

- **GIVEN** a stream that delivers the text delta `Hel`, then an `interaction.completed` event with the `interaction` listed, and then another `interaction.completed` event with status `completed`
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")` and then the outcome listed

##### Example: terminal events

| `interaction` | Outcome |
| ------------- | ------- |
| `{"status":"completed"}` | `Finished` with `COMPLETED` |
| `{"status":"completed","errors":"none"}` | `Finished` with `COMPLETED` |
| `{"status":"incomplete"}` | `Finished` with `MAX_OUTPUT_TOKENS` |
| `{"status":"failed","errors":[{"code":"safety","message":"Blocked."}]}` | `Refused` with `detail` `safety` |
| `{"status":"failed","model":5,"usage":"none","errors":[{"code":"api_error","message":"Internal error."}]}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"status":"failed"}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"status":"failed","errors":null}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"status":"failed","errors":[]}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"status":"failed","errors":[{"code":500,"message":"Internal error."}]}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| `{"status":"failed","errors":"none"}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| `{"status":"completed","usage":{"total_input_tokens":"12","total_output_tokens":5}}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| `{"status":"requires_action"}` | `InvalidResponse` with `reason` `Unexpected interaction status: requires_action` |
| `{"status":"cancelled"}` | `InvalidResponse` with `reason` `Unexpected interaction status: cancelled` |
| `{}` | `InvalidResponse` with `reason` `The interaction completed without a status` |
| absent | `InvalidResponse` whose `reason` starts with `Malformed stream event` |

#### Scenario: Finish at the output token limit while still thinking

- **GIVEN** a stream with a `thought` step, no `model_output` step and an `interaction.completed` event with status `incomplete`
- **WHEN** `invoke` is called
- **THEN** it returns a response whose `text` is empty and whose finish reason is `MAX_OUTPUT_TOKENS`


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
### Requirement: Kotlin Gemini responding model

`LKGeminiClient` SHALL report as the responding model of the `Finished` event the `model` of the `interaction` object in the `interaction.completed` event, and `null` when that object has no `model`.

#### Scenario: Report the model of the completed interaction

- **GIVEN** a stream whose `interaction.created` event has an `interaction` with the model `gemini-3.5-flash`, and whose `interaction.completed` event has the `interaction` listed
- **WHEN** the stream is collected to the `Finished` event
- **THEN** its responding model is the value listed

##### Example: responding models

| `interaction` | Responding model |
| ------------- | ---------------- |
| `{"status":"completed","model":"gemini-3.6-flash"}` | `gemini-3.6-flash` |
| `{"status":"completed"}` | `null` |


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
### Requirement: Kotlin Gemini usage mapping

`LKGeminiClient` SHALL report the usage of the `Finished` event from the `interaction.usage` of the `interaction.completed` event: `inputTokens` equal to `total_input_tokens`, `cachedInputTokens` equal to `total_cached_tokens` or `null` when it is not reported, `outputTokens` equal to `total_output_tokens` plus `total_thought_tokens`, where an unreported `total_thought_tokens` counts as zero, and `reasoningOutputTokens` equal to `total_thought_tokens` or `null` when it is not reported. When `usage` is `null` or omitted, or has no `total_input_tokens` or no `total_output_tokens`, the `Finished` event SHALL carry no usage.

#### Scenario: Map the usage of the completed interaction

- **GIVEN** a stream whose `interaction.completed` event has an `interaction` with status `completed` and the `usage` listed
- **WHEN** the stream is collected to the `Finished` event
- **THEN** its usage is as listed

##### Example: usage values

| `usage` | Usage of `Finished` |
| ------- | ------------------- |
| `{"total_input_tokens":41,"total_cached_tokens":0,"total_output_tokens":3,"total_thought_tokens":528,"total_tokens":572}` | input 41, cached 0, output 531, reasoning 528 |
| `{"total_input_tokens":5000,"total_cached_tokens":2033,"total_output_tokens":10,"total_thought_tokens":0,"total_tokens":5010}` | input 5000, cached 2033, output 10, reasoning 0 |
| `{"total_input_tokens":12,"total_output_tokens":5,"total_tokens":17}` | input 12, cached `null`, output 5, reasoning `null` |
| `null` | no usage |
| `{"total_output_tokens":5}` | no usage |
| `{"total_input_tokens":12}` | no usage |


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
### Requirement: Kotlin Gemini error mapping

In this requirement, the blocked codes are `safety`, `jailbreak`, `prohibited_content`, `blocklist`, `recitation`, `language`, `spii`, `content_blocked`, `image_safety`, `image_prohibited_content`, `image_recitation` and `image_other`, and the quota codes are `quota_exceeded` and `payment_required`.

For a response whose status code is outside 200 to 299, `LKGeminiClient` SHALL classify the body that "Kotlin HTTP exchange" of kotlin-chat-client reads. The body has one of two formats. The Interactions format is a JSON object with an `error` object whose `code` and `message` are each a string, `null` or omitted. The Google generic format is a JSON object with an `error` object whose `code` is an integer, or a JSON array whose first element is such an object.

1. In the Interactions format, a blocked code in `error.code` is `Refused` whose `detail` is the code.
2. In the Interactions format, a quota code in `error.code` is `QuotaExceeded`.
3. In the Interactions format, a status code that the default HTTP status classification of kotlin-chat-client reports as `InvalidRequest` is `InvalidRequest` whose `developerMessage` is `error.message`.
4. In the Google generic format, an array `error.details` with an entry that is an object whose `reason` is the string `API_KEY_INVALID` is `InvalidApiKey`; the client SHALL skip entries of any other shape.
5. Every other response, including a body in neither format, follows the default HTTP status classification.

The `error` object of an `error` event SHALL be classified by its `code` as listed, with no retry delay. An `error` object whose `code` or `message` is present and is neither a string nor `null` is malformed as "Kotlin Gemini stream parsing" defines.

| `error.code` | Kind |
| ------------ | ---- |
| a blocked code | `Refused` with `detail` = the code |
| a quota code | `QuotaExceeded` |
| `rate_limit_exceeded`, `too_many_requests` | `RateLimited` |
| `api_error` | `ServiceUnavailable` with `statusCode` 500 |
| `bad_gateway` | `ServiceUnavailable` with `statusCode` 502 |
| `service_unavailable` | `ServiceUnavailable` with `statusCode` 503 |
| `deadline_exceeded`, `gateway_timeout` | `ServiceUnavailable` with `statusCode` 504 |
| `authentication` | `InvalidApiKey` |
| `permission_denied` | `PermissionDenied` |
| `invalid_request` | `InvalidRequest` with `developerMessage` = `error.message` |
| any other value, or absent | as "Kotlin unrecognized stream errors" of kotlin-chat-client defines, with `error.code` as the error code |

#### Scenario: Classify HTTP error responses

- **GIVEN** an engine that answers with the status, body and header listed
- **WHEN** the stream is collected
- **THEN** the collection fails with the kind listed

##### Example: error responses

| Status | Body | Header | Kind |
| ------ | ---- | ------ | ---- |
| 400 | `{"error":{"message":"Input blocked: prohibited content.","code":"prohibited_content"}}` | none | `Refused` with `detail` `prohibited_content` |
| 400 | `{"error":{"message":"The response was blocked.","code":"safety"}}` | none | `Refused` with `detail` `safety` |
| 402 | `{"error":{"message":"Your Prepay credit balance is depleted.","code":"payment_required"}}` | none | `QuotaExceeded` |
| 429 | `{"error":{"message":"You have exceeded your daily quota.","code":"quota_exceeded"}}` | `retry-after: 20` | `QuotaExceeded` |
| 429 | `{"error":{"message":"Rate limit exceeded. Please retry in 27s.","code":"too_many_requests"}}` | `retry-after: 27` | `RateLimited` with `retryAfter` 27 seconds |
| 429 | `{"error":{"message":"Rate limit exceeded.","code":"rate_limit_exceeded"}}` | none | `RateLimited` with `retryAfter` `null` |
| 400 | `{"error":{"message":"max_output_tokens greater than 1048576 is not supported.","code":"invalid_request"}}` | none | `InvalidRequest` with `developerMessage` `max_output_tokens greater than 1048576 is not supported.` |
| 404 | `{"error":{"message":"Model 'gemini-0' not found.","code":"not_found"}}` | none | `InvalidRequest` with `developerMessage` `Model 'gemini-0' not found.` |
| 409 | `{"error":{"message":"The request conflicts with another request.","code":"conflict"}}` | none | `InvalidRequest` with `developerMessage` `The request conflicts with another request.` |
| 400 | `{"error":{"code":"invalid_request"}}` | none | `InvalidRequest` with `developerMessage` `null` |
| 503 | `{"error":{"message":"This model is currently experiencing high demand.","code":"service_unavailable"}}` | `retry-after: 5` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` 5 seconds |
| 500 | `{"error":{"message":"An internal error has occurred.","code":"api_error"}}` | none | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| 400 | `[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"API_KEY_INVALID","domain":"googleapis.com"}]}}]` | none | `InvalidApiKey` |
| 400 | `{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"@type":"type.googleapis.com/google.rpc.LocalizedMessage","locale":"en-US"},{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"API_KEY_INVALID"}]}}` | none | `InvalidApiKey` |
| 401 | `[{"error":{"code":401,"message":"API key not valid. Please pass a valid API key.","status":"UNAUTHENTICATED","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"ACCESS_TOKEN_TYPE_UNSUPPORTED"}]}}]` | none | `InvalidApiKey` |
| 403 | `[{"error":{"code":403,"message":"Permission denied on the service.","status":"PERMISSION_DENIED","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"ACCESS_DENIED"}]}}]` | none | `PermissionDenied` |
| 400 | `[{"error":{"code":400,"message":"Request contains an invalid argument.","status":"INVALID_ARGUMENT"}}]` | none | `InvalidRequest` with `developerMessage` `null` |
| 400 | `[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT"}}]` | none | `InvalidRequest` with `developerMessage` `null` |
| 400 | `[{"error":{"code":400,"message":5,"details":["x",{"reason":5},{"reason":"API_KEY_INVALID"}]}}]` | none | `InvalidApiKey` |
| 400 | `[{"error":{"code":"invalid_request","details":[{"reason":"API_KEY_INVALID"}]}}]` | none | `InvalidRequest` with `developerMessage` `null` |
| 400 | `{"error":{"code":400,"message":"Bad request.","details":"API_KEY_INVALID"}}` | none | `InvalidRequest` with `developerMessage` `null` |
| 400 | `[]` | none | `InvalidRequest` with `developerMessage` `null` |
| 502 | `not json` | none | `ServiceUnavailable` with `statusCode` 502 and `retryAfter` `null` |

#### Scenario: Error event in the middle of a stream

- **GIVEN** a stream that delivers the text delta `Hel`, then an `error` event with the `error` listed, and then an `interaction.completed` event with status `completed`
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`
- **AND** the collection then fails as listed

##### Example: error events

| `error` | Failure |
| ------- | ------- |
| `{"code":"safety","message":"Blocked."}` | `Refused` with `detail` `safety` |
| `{"code":"recitation","message":"Blocked."}` | `Refused` with `detail` `recitation` |
| `{"code":"rate_limit_exceeded","message":"Rate limit exceeded."}` | `RateLimited` with `retryAfter` `null` |
| `{"code":"too_many_requests","message":"Too many requests."}` | `RateLimited` with `retryAfter` `null` |
| `{"code":"quota_exceeded","message":"Daily quota exceeded."}` | `QuotaExceeded` |
| `{"code":"api_error","message":"Internal error."}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"code":"bad_gateway","message":"Bad gateway."}` | `ServiceUnavailable` with `statusCode` 502 and `retryAfter` `null` |
| `{"code":"service_unavailable","message":"High demand."}` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` `null` |
| `{"code":"gateway_timeout","message":"Deadline expired before operation could complete."}` | `ServiceUnavailable` with `statusCode` 504 and `retryAfter` `null` |
| `{"code":"deadline_exceeded","message":"Deadline exceeded."}` | `ServiceUnavailable` with `statusCode` 504 and `retryAfter` `null` |
| `{"code":"authentication","message":"API key not valid."}` | `InvalidApiKey` |
| `{"code":"permission_denied","message":"Permission denied."}` | `PermissionDenied` |
| `{"code":"invalid_request","message":"Invalid request."}` | `InvalidRequest` with `developerMessage` `Invalid request.` |
| `{"code":"new_unknown_code","message":"Something went wrong."}` | `InvalidResponse` with `reason` `Unrecognized stream error code new_unknown_code: Something went wrong.` |
| `{"code":null,"message":"Something went wrong."}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| absent | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| `{"code":500,"message":"Something went wrong."}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |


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
### Requirement: Kotlin Gemini API key secrecy

The API key SHALL appear only in the `x-goog-api-key` header of the requests that the client sends. `toString()` of `LKGeminiClient` SHALL be `LKGeminiClient(shouldStoreResponses=<value>)`, and the request URL SHALL have no query string.

After the request passes the checks of "Kotlin chat request content" and before the engine receives anything, the client SHALL check that every character of the API key is a visible ASCII character, U+0021 through U+007E. When any character is outside that range, the collection SHALL fail with `LKAIException.InvalidApiKey` whose `cause` is `null`, and the engine SHALL receive no request, because HTTP libraries put an invalid header value into the message of the exception they throw. An empty key passes this check and is rejected by the service.

#### Scenario: Describe a configured client and its errors

- **GIVEN** an `LKGeminiClient` created with the API key `AQ.secret-123` and an engine that answers with status 401 and an `error.message` of `API key not valid: AQ.secret-123.`
- **WHEN** `toString()` of the client is read and the stream is collected
- **THEN** `toString()` is `LKGeminiClient(shouldStoreResponses=false)`
- **AND** the `message` and `toString()` of the thrown `LKAIException` do not contain `AQ.secret-123`
- **AND** the recorded request URL is `https://generativelanguage.googleapis.com/v1/interactions` with no query string

#### Scenario: Reject an API key that is not visible ASCII

- **GIVEN** an `LKGeminiClient` created with an API key from the table below and an engine that records every request
- **WHEN** the stream of a valid request is collected
- **THEN** the collection fails with `LKAIException.InvalidApiKey` whose `cause` is `null`
- **AND** the engine receives no request

##### Example: API keys outside visible ASCII

| API key | Character outside U+0021 through U+007E |
| ------- | --------------------------------------- |
| `AQ.key` followed by LF | U+000A |
| one space followed by `AQ.key` | U+0020 |
| `AQ.key` followed by U+00A0 | U+00A0 |

#### Scenario: Validate the request before the API key

- **GIVEN** an `LKGeminiClient` created with the API key `AQ.key` followed by a line feed and an engine that records every request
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