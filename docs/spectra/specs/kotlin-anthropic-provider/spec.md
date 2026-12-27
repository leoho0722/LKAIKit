# kotlin-anthropic-provider Specification

## Purpose

The kotlin-anthropic-provider capability defines `LKAnthropicClient` of the Kotlin Multiplatform edition of LKAIKit: how an app creates it from an API key or an access token and its own Ktor engine, the Messages API request it sends, and how it maps the Messages API stream, usage, stop reasons and errors onto the kotlin-chat-client contract, matching the Swift edition's Anthropic client on every target of the library.

## Requirements

### Requirement: Kotlin Anthropic client construction

The library SHALL provide `LKAnthropicClient(apiKey: String, engine: io.ktor.client.engine.HttpClientEngine)` in the package `io.github.leoho0722.lkaikit.anthropic`, implementing `LKAIChatClient`. The client SHALL use the engine as "Kotlin HTTP exchange" of kotlin-chat-client defines. The library SHALL NOT read the API key from anywhere other than the constructor argument and SHALL NOT persist it.

#### Scenario: Two clients with their own engines

- **GIVEN** two clients created with the API keys `key-a` and `key-b` and two recording engines `A` and `B`
- **WHEN** the stream of one request is collected on each client
- **THEN** engine `A` receives one request whose `x-api-key` is `key-a`
- **AND** engine `B` receives one request whose `x-api-key` is `key-b`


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
### Requirement: Kotlin Messages API request

When the stream of a valid request is collected, `LKAnthropicClient` SHALL send a POST request to `https://api.anthropic.com/v1/messages` with the header that carries its credential, which is `x-api-key` set to the API key for a client created from an API key and is defined by "Kotlin Anthropic access token authorization" for a client created from an access token, the header `anthropic-version` set to `2026-10-21`, and the header `content-type` set to `application/json`. The JSON body SHALL contain `model`, `max_tokens` set to `maxOutputTokens`, `messages` holding each message's role (`user` or `assistant`) and text as `content` in order, `stream` set to `true`, `system` only when the request has a system prompt, and `output_config` set to `{"effort": <name>}` only when the request has an effort level. The body SHALL NOT contain `temperature`, `top_p`, `top_k`, `thinking` or `fallbacks`, and the request SHALL NOT contain an `anthropic-beta` header.

#### Scenario: Send a request with a system prompt

- **GIVEN** an `LKAnthropicClient` created with the API key `test-key` and a recording engine
- **WHEN** the stream of a request with the model `claude-opus-5-5`, the system prompt `Be brief.`, `maxOutputTokens` 1024 and one user message `Hi` is collected
- **THEN** the recorded request is a POST to `https://api.anthropic.com/v1/messages`
- **AND** its headers include `x-api-key: test-key`, `anthropic-version: 2026-10-21` and `content-type: application/json`
- **AND** its body, compared as a JSON value, equals `{"model":"claude-opus-5-5","max_tokens":1024,"system":"Be brief.","messages":[{"role":"user","content":"Hi"}],"stream":true}`

#### Scenario: Omit optional fields

- **GIVEN** an `LKAnthropicClient` created with a recording engine
- **WHEN** the stream of a request without a system prompt and without an effort level, with one user message and one assistant message, is collected
- **THEN** the recorded body has no `system` and no `output_config` key
- **AND** its `messages` holds the user message with role `user` and then the assistant message with role `assistant`

#### Scenario: Send the effort level

- **GIVEN** an `LKAnthropicClient` created with a recording engine
- **WHEN** the stream of a request with an effort level is collected
- **THEN** the recorded body has `output_config` equal to the value listed for that level
- **AND** the request has no `anthropic-beta` header

##### Example: effort levels

| Effort level | `output_config` |
| ------------ | --------------- |
| `NO_REASONING` | `{"effort":"none"}` |
| `MINIMAL` | `{"effort":"minimal"}` |
| `LOW` | `{"effort":"low"}` |
| `MEDIUM` | `{"effort":"medium"}` |
| `HIGH` | `{"effort":"high"}` |
| `XHIGH` | `{"effort":"xhigh"}` |
| `MAX` | `{"effort":"max"}` |


<!-- @trace
source: add-anthropic-access-token
updated: 2026-12-27
code:
  - AGENTS.md
  - README.md
  - Sources/LKAIAnthropic/LKAnthropicClient.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift
  - Tests/LKAIKitTests/ExportsTests.swift
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIException.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicCredentialKind.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
tests:
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
-->

---
### Requirement: Kotlin Anthropic stream parsing

`LKAnthropicClient` SHALL read the events of the stream as "Kotlin event stream decoding" of kotlin-chat-client defines, SHALL identify each event by the `type` field of the JSON data and SHALL ignore the SSE event name. An event whose data is not a JSON object, has no string `type`, or whose recognized type lacks a required field or has a field of the wrong JSON type SHALL fail the collection with `LKAIException.InvalidResponse` whose `reason` starts with `Malformed stream event`. Events of the types `ping` and `content_block_stop`, content blocks and deltas of every type other than those named in this capability, and event types it does not know SHALL produce no event.

#### Scenario: Skip thinking deltas and ping events

- **GIVEN** the stream events, in order: `message_start`; `content_block_start` of type `thinking`; `content_block_delta` of type `thinking_delta`; `content_block_stop`; `ping`; `content_block_start` of type `text`; `content_block_delta` of type `text_delta` with text `Hel`; `content_block_delta` of type `text_delta` with text `lo`; `content_block_stop`; `message_delta` with `stop_reason` `end_turn`; `message_stop`
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`, `TextDelta("lo")` and a `Finished` whose finish reason is `COMPLETED`

#### Scenario: Malformed events

- **GIVEN** a stream whose first event has the data listed
- **WHEN** the stream is collected
- **THEN** the collection fails with `LKAIException.InvalidResponse` whose `reason` starts with `Malformed stream event`

##### Example: malformed data

| Event data | Why it is malformed |
| ---------- | ------------------- |
| `not json` | not JSON |
| `{"index":0}` | no `type` |
| `{"type":"content_block_delta","index":0,"delta":{"type":"text_delta"}}` | `text_delta` without `text` |
| `{"type":"message_start"}` | `message_start` without `message` |
| `{"type":"message_delta","usage":{"output_tokens":5}}` | `message_delta` without `delta` |
| `{"type":"message_delta","delta":{"stop_reason":null},"usage":{"output_tokens":"5"}}` | a usage count that is a string |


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
### Requirement: Kotlin Anthropic responding model

`LKAnthropicClient` SHALL report as the responding model of the `Finished` event the `model` of the message in the `message_start` event, and `null` when that event has no model. A content block of type `fallback` SHALL produce no event and SHALL NOT change the responding model.

#### Scenario: Report the model of message_start

- **GIVEN** a stream whose `message_start` message model is `claude-haiku-5-5`, with one text delta `Hi`, stop reason `end_turn` and `message_stop`
- **WHEN** the stream is collected
- **THEN** the `Finished` event has the responding model `claude-haiku-5-5`


<!-- @trace
source: add-android-library
updated: 2026-12-22
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/kotlin.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/build.gradle.kts
  - kotlin/gradle.properties
  - kotlin/gradle/libs.versions.toml
  - kotlin/gradle/wrapper/gradle-wrapper.jar
  - kotlin/gradle/wrapper/gradle-wrapper.properties
  - kotlin/gradlew
  - kotlin/gradlew.bat
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/androidMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIApiKey.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatCompletion.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequest.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatResponse.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIException.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitter.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessageRole.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventMapping.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParser.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUsage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8Decoder.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicTestEvents.kt
  - kotlin/lkaikit/src/iosMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.ios.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.jvm.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
  - kotlin/settings.gradle.kts
tests:
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-release.sh
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIExceptionTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIValueTypesTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin Anthropic stop reason mapping

`LKAnthropicClient` SHALL use the last non-null `stop_reason` that a `message_delta` event reports, together with the `stop_details.category` of that same event, and SHALL emit the `Finished` event or fail when the `message_stop` event arrives, mapping the stop reason as listed. A `message_stop` without any reported stop reason SHALL fail with `LKAIException.InvalidResponse` whose `reason` is `The stream reported no stop reason`.

#### Scenario: Map stop reasons

- **GIVEN** a stream whose `message_delta` event reports the `stop_reason` and `stop_details` listed, followed by `message_stop`
- **WHEN** the stream is collected
- **THEN** the outcome is as listed

##### Example: stop reasons

| `stop_reason` | `stop_details` | Outcome |
| ------------- | -------------- | ------- |
| `end_turn` | none | `Finished` with `COMPLETED` |
| `stop_sequence` | none | `Finished` with `COMPLETED` |
| `max_tokens` | none | `Finished` with `MAX_OUTPUT_TOKENS` |
| `model_context_window_exceeded` | none | `Finished` with `CONTEXT_WINDOW_EXCEEDED` |
| `refusal` | `{"type":"refusal","category":"cyber"}` | `Refused` with `detail` `cyber` |
| `refusal` | none | `Refused` with `detail` `null` |
| `refusal` | `{"type":"refusal","category":null}` | `Refused` with `detail` `null` |
| `tool_use` | none | `InvalidResponse` with `reason` `Unexpected stop reason: tool_use` |

#### Scenario: Finish without a stop reason

- **GIVEN** a stream with `message_start` followed by `message_stop` and no `message_delta`
- **WHEN** the stream is collected
- **THEN** the collection fails with `LKAIException.InvalidResponse` whose `reason` is `The stream reported no stop reason`

#### Scenario: A later null stop reason keeps the earlier one

- **GIVEN** a stream with a `message_delta` whose `stop_reason` is `max_tokens`, then a `message_delta` whose `stop_reason` is `null`, then `message_stop`
- **WHEN** the stream is collected
- **THEN** the `Finished` event has the finish reason `MAX_OUTPUT_TOKENS`


<!-- @trace
source: add-android-library
updated: 2026-12-22
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/kotlin.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/build.gradle.kts
  - kotlin/gradle.properties
  - kotlin/gradle/libs.versions.toml
  - kotlin/gradle/wrapper/gradle-wrapper.jar
  - kotlin/gradle/wrapper/gradle-wrapper.properties
  - kotlin/gradlew
  - kotlin/gradlew.bat
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/androidMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIApiKey.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatCompletion.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequest.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatResponse.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIException.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitter.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessageRole.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventMapping.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParser.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUsage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8Decoder.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicTestEvents.kt
  - kotlin/lkaikit/src/iosMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.ios.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.jvm.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
  - kotlin/settings.gradle.kts
tests:
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-release.sh
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIExceptionTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIValueTypesTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin Anthropic usage mapping

`LKAnthropicClient` SHALL read the counts `input_tokens`, `cache_creation_input_tokens`, `cache_read_input_tokens`, `output_tokens` and `output_tokens_details.thinking_tokens` from the `usage` of the `message_start` message and from the top-level `usage` of each `message_delta` event, where a later reported value replaces the earlier one and a count that is `null` or omitted keeps the earlier value. The `Finished` event SHALL carry `inputTokens` equal to `input_tokens` plus `cache_creation_input_tokens` plus `cache_read_input_tokens` (an unreported cache count counts as zero), `cachedInputTokens` equal to `cache_read_input_tokens` or `null` when it was never reported, `outputTokens` equal to `output_tokens`, and `reasoningOutputTokens` equal to `thinking_tokens` or `null` when it was never reported. When `input_tokens` or `output_tokens` was never reported, the `Finished` event SHALL carry no usage.

#### Scenario: Combine usage from the start and delta events

- **GIVEN** a stream whose `message_start` and `message_delta` events report the counts listed
- **WHEN** the stream is collected to the `Finished` event
- **THEN** its usage is as listed

##### Example: usage combinations

| `message_start` usage | `message_delta` usage | Usage of `Finished` |
| --------------------- | --------------------- | ------------------- |
| `input_tokens` 10, `cache_creation_input_tokens` 5, `cache_read_input_tokens` 20, `output_tokens` 1 | `output_tokens` 7 | input 35, cached 20, output 7, reasoning `null` |
| `input_tokens` 12 | `output_tokens` 120, `output_tokens_details.thinking_tokens` 100 | input 12, cached `null`, output 120, reasoning 100 |
| none | `input_tokens` 12, `cache_read_input_tokens` `null`, `output_tokens` 30 | input 12, cached `null`, output 30, reasoning `null` |
| none | `output_tokens` 5 | no usage |


<!-- @trace
source: add-android-library
updated: 2026-12-22
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/kotlin.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/build.gradle.kts
  - kotlin/gradle.properties
  - kotlin/gradle/libs.versions.toml
  - kotlin/gradle/wrapper/gradle-wrapper.jar
  - kotlin/gradle/wrapper/gradle-wrapper.properties
  - kotlin/gradlew
  - kotlin/gradlew.bat
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/androidMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIApiKey.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatCompletion.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequest.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatResponse.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIException.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitter.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessageRole.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventMapping.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParser.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUsage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8Decoder.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicTestEvents.kt
  - kotlin/lkaikit/src/iosMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.ios.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.jvm.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
  - kotlin/settings.gradle.kts
tests:
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-release.sh
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIExceptionTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIValueTypesTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin Anthropic error mapping

For a response whose status code is outside 200 to 299, `LKAnthropicClient` SHALL classify the body that "Kotlin HTTP exchange" of kotlin-chat-client reads by `error.type` of its JSON as listed, and SHALL fall back to the default HTTP status classification of kotlin-chat-client when the body is not a JSON object with an `error` object, when `error.type` is missing, or when `error.type` is not listed. An `error` event inside a stream SHALL be classified by the same rules, with 500 as the status code for `api_error`, 529 for `overloaded_error`, 504 for `timeout_error`, and no retry delay; an `error` event that matches no rule SHALL follow "Kotlin unrecognized stream errors" of kotlin-chat-client with `error.type` as the error code.

| `error.type` | Condition | Kind |
| ------------ | --------- | ---- |
| `authentication_error` | none | `InvalidApiKey` |
| `permission_error` | none | `PermissionDenied` |
| `billing_error` | none | `QuotaExceeded` |
| `rate_limit_error` | `error.details.error_code` is `enforced_spend_limit_reached` | `QuotaExceeded` |
| `rate_limit_error` | otherwise | `RateLimited` with `retryAfter` from the `retry-after` header |
| `invalid_request_error` | `error.message` starts with `You have reached your specified` | `QuotaExceeded` |
| `invalid_request_error` | otherwise | `InvalidRequest` with `developerMessage` = `error.message` |
| `not_found_error`, `request_too_large` | none | `InvalidRequest` with `developerMessage` = `error.message` |
| `api_error`, `overloaded_error`, `timeout_error` | none | `ServiceUnavailable` with the HTTP status code and `retryAfter` from the `retry-after` header |

#### Scenario: Classify HTTP error responses

- **GIVEN** an engine that answers with the status, body and header listed
- **WHEN** the stream is collected
- **THEN** the collection fails with the kind listed

##### Example: error responses

| Status | Body or `error.type` | Header | Kind |
| ------ | -------------------- | ------ | ---- |
| 401 | `authentication_error` | none | `InvalidApiKey` |
| 403 | `permission_error` | none | `PermissionDenied` |
| 402 | `billing_error` | none | `QuotaExceeded` |
| 429 | `rate_limit_error` | `retry-after: 20` | `RateLimited` with `retryAfter` 20 seconds |
| 429 | `rate_limit_error` with `error.details.error_code` `enforced_spend_limit_reached` | none | `QuotaExceeded` |
| 400 | `invalid_request_error` with `error.message` `max_tokens: too large` | none | `InvalidRequest` with `developerMessage` `max_tokens: too large` |
| 400 | `invalid_request_error` with `error.message` `You have reached your specified API usage limits. You will regain access on 2026-12-01 at 00:00 UTC.` | none | `QuotaExceeded` |
| 529 | `overloaded_error` | `retry-after: 10` | `ServiceUnavailable` with `statusCode` 529 and `retryAfter` 10 seconds |
| 500 | `api_error` | none | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| 504 | `timeout_error` | `retry-after: 7` | `ServiceUnavailable` with `statusCode` 504 and `retryAfter` 7 seconds |
| 409 | `conflict_error` | none | `InvalidRequest` with `developerMessage` `null` |
| 502 | `not json` | none | `ServiceUnavailable` with `statusCode` 502 and `retryAfter` `null` |
| 400 | `error` object without `type`, `error.message` `Bad request` | none | `InvalidRequest` with `developerMessage` `null` |

#### Scenario: Error event in the middle of a stream

- **GIVEN** a stream that delivers the text delta `Hel` and then an `error` event with the data listed
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`
- **AND** the collection then fails as listed

##### Example: error events

| `error` event data | Failure |
| ------------------ | ------- |
| `error.type` `overloaded_error` | `ServiceUnavailable` with `statusCode` 529 and `retryAfter` `null` |
| `error.type` `api_error` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `error.type` `timeout_error` | `ServiceUnavailable` with `statusCode` 504 and `retryAfter` `null` |
| `error.type` `rate_limit_error` | `RateLimited` with `retryAfter` `null` |
| `{"type":"error","error":{"type":"brand_new_error","message":"Something new"}}` | `InvalidResponse` with `reason` `Unrecognized stream error code brand_new_error: Something new` |
| `{"type":"error","error":{"message":"Something"}}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"type":"error"}` without an `error` object | `InvalidResponse` whose `reason` starts with `Malformed stream event` |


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
### Requirement: Kotlin Anthropic API key secrecy

The API key SHALL appear only in the `x-api-key` header of the requests that the client sends. `toString()` of `LKAnthropicClient` SHALL be `LKAnthropicClient()`, and the request URL SHALL have no query string.

After the request passes the checks of `Kotlin chat request content` and before the engine receives anything, the client SHALL check that every character of the API key is a visible ASCII character, U+0021 through U+007E. When any character is outside that range, the collection SHALL fail with `LKAIException.InvalidApiKey` whose `cause` is `null`, and the engine SHALL receive no request. HTTP libraries validate header values and put the whole value into the message of the exception they throw, so without this check a key that ends with a line feed or contains a non-ASCII character would reach the `cause` of an `LKAIException`. An empty key passes this check and is rejected by the service.

#### Scenario: Describe a configured client and its errors

- **GIVEN** an `LKAnthropicClient` created with the API key `sk-ant-secret-123` and an engine that answers with status 401
- **WHEN** `toString()` of the client is read and the stream is collected
- **THEN** `toString()` is `LKAnthropicClient()`
- **AND** the `message` and `toString()` of the thrown `LKAIException` do not contain `sk-ant-secret-123`
- **AND** the recorded request URL is `https://api.anthropic.com/v1/messages` with no query string

#### Scenario: Reject an API key that is not visible ASCII

- **GIVEN** an `LKAnthropicClient` created with an API key from the table below and an engine that records every request
- **WHEN** the stream of a valid request is collected
- **THEN** the collection fails with `LKAIException.InvalidApiKey` whose `cause` is `null`
- **AND** the engine receives no request

##### Example: API keys outside visible ASCII

| API key | Character outside U+0021 through U+007E |
| ------- | --------------------------------------- |
| `sk-ant-key` followed by LF | U+000A |
| `sk-ant-key` followed by CR LF | U+000D |
| one space followed by `sk-ant-key` | U+0020 |
| `sk-ant`, a tab, then `key` | U+0009 |
| `sk-ant-key` followed by U+00A0 | U+00A0 |

#### Scenario: Validate the request before the API key

- **GIVEN** an `LKAnthropicClient` created with the API key `sk-ant-key` followed by a line feed and an engine that records every request
- **WHEN** the stream of a request whose `model` is the empty string is collected
- **THEN** the collection fails with `LKAIException.InvalidRequest` whose `developerMessage` is `model must not be empty`
- **AND** the engine receives no request

<!-- @trace
source: add-android-library
updated: 2026-12-22
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/kotlin.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/build.gradle.kts
  - kotlin/gradle.properties
  - kotlin/gradle/libs.versions.toml
  - kotlin/gradle/wrapper/gradle-wrapper.jar
  - kotlin/gradle/wrapper/gradle-wrapper.properties
  - kotlin/gradlew
  - kotlin/gradlew.bat
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/androidMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIApiKey.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatCompletion.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequest.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatResponse.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIException.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitter.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessageRole.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventMapping.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParser.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUsage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8Decoder.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicTestEvents.kt
  - kotlin/lkaikit/src/iosMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.ios.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.jvm.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
  - kotlin/settings.gradle.kts
tests:
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-release.sh
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIExceptionTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIValueTypesTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
### Requirement: Kotlin Anthropic access token authorization

The library SHALL provide `LKAnthropicClient.withAccessToken(accessToken: String, engine: io.ktor.client.engine.HttpClientEngine)`, a function of the companion object that returns an `LKAnthropicClient`. A client created from an access token SHALL send the header `Authorization` set to `Bearer`, one space and the access token, and SHALL NOT send the header `x-api-key`. Apart from this header, its requests, its stream parsing and its error mapping SHALL equal those of a client created from an API key. How the app created the client SHALL be the only thing that selects the header; the client SHALL NOT derive the kind of a credential from its text.

The access token SHALL appear only in the `Authorization` header of the requests that the client sends, and `toString()` of the client SHALL be `LKAnthropicClient()`. The rules that "Kotlin Anthropic API key secrecy" sets for the characters of an API key and "Kotlin credential redaction in errors" of kotlin-chat-client sets for its text in errors SHALL apply to the access token. The library SHALL NOT renew the access token, SHALL NOT persist it, and SHALL NOT check when it expires; it SHALL report an access token that the API rejects through "Kotlin Anthropic error mapping", like an API key that the API rejects.

#### Scenario: Send a request with an access token

- **GIVEN** an `LKAnthropicClient` created from the access token `test-token` and a recording engine
- **WHEN** the stream of a request with the model `claude-opus-5-5`, the system prompt `Be brief.`, `maxOutputTokens` 1024 and one user message `Hi` is collected
- **THEN** the recorded request is a POST to `https://api.anthropic.com/v1/messages`
- **AND** its headers include `Authorization: Bearer test-token`, `anthropic-version: 2026-10-21` and `content-type: application/json`
- **AND** it has no `x-api-key` header and no `anthropic-beta` header
- **AND** its body, compared as a JSON value, equals `{"model":"claude-opus-5-5","max_tokens":1024,"system":"Be brief.","messages":[{"role":"user","content":"Hi"}],"stream":true}`

#### Scenario: Select the header by how the client was created

- **GIVEN** an `LKAnthropicClient` created as listed from the credential listed and a recording engine
- **WHEN** the stream of a valid request is collected
- **THEN** the credential appears only in the header listed, with the value listed
- **AND** the request does not have the other header listed

##### Example: credential headers

| Created from | Credential | Header | Value | Other header |
| ------------ | ---------- | ------ | ----- | ------------ |
| API key | `sk-ant-api03-test` | `x-api-key` | `sk-ant-api03-test` | `Authorization` |
| API key | `sk-ant-oat01-test` | `x-api-key` | `sk-ant-oat01-test` | `Authorization` |
| access token | `sk-ant-oat01-test` | `Authorization` | `Bearer sk-ant-oat01-test` | `x-api-key` |
| access token | `sk-ant-api03-test` | `Authorization` | `Bearer sk-ant-api03-test` | `x-api-key` |

#### Scenario: Report an access token that the API rejects

- **GIVEN** an `LKAnthropicClient` created from the access token `sk-ant-oat01-secret-123` and an engine that answers with the status and body listed
- **WHEN** `toString()` of the client is read and the stream is collected
- **THEN** `toString()` is `LKAnthropicClient()`
- **AND** the collection fails with the kind listed
- **AND** the `message` and `toString()` of the thrown `LKAIException` do not contain `sk-ant-oat01-secret-123`

##### Example: rejected access tokens

| Status | Body | Kind |
| ------ | ---- | ---- |
| 401 | `{"type":"error","error":{"type":"authentication_error","message":"Token sk-ant-oat01-secret-123 has expired."}}` | `InvalidApiKey` |
| 403 | `{"type":"error","error":{"type":"permission_error","message":"Token sk-ant-oat01-secret-123 has no access."}}` | `PermissionDenied` |
| 400 | `{"type":"error","error":{"type":"invalid_request_error","message":"Token sk-ant-oat01-secret-123 is malformed."}}` | `InvalidRequest` with `developerMessage` `Token [REDACTED] is malformed.` |

#### Scenario: Reject an access token that is not visible ASCII

- **GIVEN** an `LKAnthropicClient` created from an access token from the table below and an engine that records every request
- **WHEN** the stream of a valid request is collected
- **THEN** the collection fails with `LKAIException.InvalidApiKey` whose `cause` is `null`
- **AND** the engine receives no request

##### Example: access tokens outside visible ASCII

| Access token | Character outside U+0021 through U+007E |
| ------------ | --------------------------------------- |
| `sk-ant-oat01-token` followed by LF | U+000A |
| one space followed by `sk-ant-oat01-token` | U+0020 |
| `sk-ant-oat01-token` followed by U+00A0 | U+00A0 |

<!-- @trace
source: add-anthropic-access-token
updated: 2026-12-27
code:
  - AGENTS.md
  - README.md
  - Sources/LKAIAnthropic/LKAnthropicClient.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift
  - Tests/LKAIKitTests/ExportsTests.swift
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIException.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicCredentialKind.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
tests:
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
-->