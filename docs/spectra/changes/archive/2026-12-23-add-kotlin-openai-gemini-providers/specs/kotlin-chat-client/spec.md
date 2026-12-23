## ADDED Requirements

### Requirement: Kotlin HTTP exchange

Each client of this library SHALL be created with an `io.ktor.client.engine.HttpClientEngine` that the app provides. Every request of a client SHALL go through the engine given to that client and through no other engine, and the library SHALL keep no global or shared state between clients. Each collection SHALL create its own Ktor `HttpClient` on that engine with no plugins installed by the app and SHALL close it when the collection ends; the library SHALL NOT close the engine. The library SHALL NOT write any log.

The client SHALL NOT follow redirects. For a response whose status code is outside 200 to 299, including a 3xx response, the client SHALL read at most 65,536 bytes of the body, decode them as UTF-8 as "Kotlin event stream decoding" defines, and classify the response by the rules of its provider, and by "Kotlin default HTTP status classification" when those rules do not classify it.

#### Scenario: The engine stays usable after a collection

- **GIVEN** a client of this library created with an engine that answers with a complete stream
- **WHEN** its stream is collected to the end twice in a row
- **THEN** both collections emit a `Finished` event

#### Scenario: Do not follow a redirect

- **GIVEN** a client of this library whose engine answers the first request with status 307, the header `location: https://example.com/elsewhere` and the body `not json`
- **WHEN** the stream is collected
- **THEN** the engine receives exactly one request
- **AND** the collection fails with `LKAIException.InvalidResponse` whose `reason` is `Unexpected HTTP status 307`

#### Scenario: Read at most 65,536 bytes of an error body

- **GIVEN** a client of this library whose provider classifies status 400 with a JSON error body as `InvalidRequest` carrying the message in that body
- **AND** an engine that answers with status 400 and such a body, whose message `<text>` is the letter `a` repeated so that the body has the size listed
- **WHEN** the stream is collected
- **THEN** the collection fails with the error listed

##### Example: error body sizes

| Body size in bytes | Error |
| ------------------ | ----- |
| 65,536 | `InvalidRequest` whose `developerMessage` is `<text>` |
| 65,537 | `InvalidRequest` whose `developerMessage` is `null`, from the default classification, because the first 65,536 bytes are not a JSON object |

---
### Requirement: Kotlin event stream decoding

Every client of this library SHALL split the body of a successful response into lines at CR, LF and CRLF, decode each line as UTF-8 the way the Swift edition does, replacing each maximal subpart of an ill-formed byte sequence with one U+FFFD on every target, and parse server-sent events from the lines: a line that starts with `:` is a comment, a `data` field appends its value and a LF to the event data, at most one space after the colon is removed, and an empty line dispatches the event with the final LF removed when the data is not empty.

#### Scenario: Parse the same events from different line endings

- **GIVEN** the same stream of events delivered once with LF, once with CRLF and once with CR line endings, split across body chunks at arbitrary byte positions including inside a multi-byte UTF-8 character
- **WHEN** each stream is collected
- **THEN** all three collections emit the same events

#### Scenario: Replace ill-formed UTF-8 the same way on every target

- **GIVEN** a line of the response body whose bytes are listed, followed by LF
- **WHEN** the line is decoded on the JVM, on Android and on iOS
- **THEN** the decoded text is the one listed, on every target and in the Swift edition

##### Example: ill-formed bytes

| Bytes | Decoded text |
| ----- | ------------ |
| `FF` | one U+FFFD |
| `E4 B8 61` | one U+FFFD followed by `a` |
| `C0 AF` | two U+FFFD |
| `ED A0 80` | three U+FFFD |
| `F4 90 80 80` | four U+FFFD |

## MODIFIED Requirements

### Requirement: Kotlin chat request content

The library SHALL provide `LKAIChatRequest` with the properties `model: String`, `messages: List<LKAIMessage>`, `systemPrompt: String?` (default `null`), `maxOutputTokens: Int` and `effort: LKAIEffort?` (default `null`), and `LKAIMessage` with `role: LKAIMessageRole` (`USER` or `ASSISTANT`) and `text: String`. `LKAIEffort` SHALL have the entries `NO_REASONING`, `MINIMAL`, `LOW`, `MEDIUM`, `HIGH`, `XHIGH` and `MAX`, in this order, and `LKAIMessageRole` the entries `USER` and `ASSISTANT`, in this order. Creating a request SHALL NOT validate it. When a client of this library collects the stream of a request, it SHALL validate the request before sending any network request and SHALL fail with `LKAIException.InvalidRequest` for the first rule that the request violates, in this order: `model` is the empty string, `messages` is empty, `maxOutputTokens` is less than 1. A model name that consists only of whitespace SHALL pass validation.

#### Scenario: Reject an invalid request before sending it

- **GIVEN** a client of this library whose engine records every request it receives
- **WHEN** the stream of a request that violates a rule is collected
- **THEN** the collection fails with `LKAIException.InvalidRequest` whose `developerMessage` is the message listed
- **AND** the engine receives no request

##### Example: validation rules

| Request | `developerMessage` |
| ------- | ------------------ |
| `model` is `""`, one message, `maxOutputTokens` 16 | `model must not be empty` |
| `model` is `claude-haiku-5-5`, no messages, `maxOutputTokens` 16 | `messages must not be empty` |
| `model` is `claude-haiku-5-5`, one message, `maxOutputTokens` 0 | `maxOutputTokens must be at least 1` |
| `model` is `""`, no messages, `maxOutputTokens` 0 | `model must not be empty` |

#### Scenario: Create a request without validating it

- **GIVEN** the model `""`, no messages and `maxOutputTokens` 0
- **WHEN** an `LKAIChatRequest` is created from them
- **THEN** the creation succeeds
- **AND** the request has those values, with `systemPrompt` and `effort` `null`

#### Scenario: Accept a model name of whitespace

- **GIVEN** a request whose `model` is a single space, with one user message and `maxOutputTokens` 16
- **WHEN** its stream is collected with an engine that answers with a complete stream
- **THEN** the request is sent

#### Scenario: List the effort levels and roles

- **GIVEN** the enums `LKAIEffort` and `LKAIMessageRole`
- **WHEN** the names of their `entries` are read
- **THEN** they are `NO_REASONING`, `MINIMAL`, `LOW`, `MEDIUM`, `HIGH`, `XHIGH`, `MAX` and `USER`, `ASSISTANT`, in this order

---
### Requirement: Kotlin streaming call

The library SHALL provide the interface `LKAIChatClient` with `fun stream(request: LKAIChatRequest): Flow<LKAIChatStreamEvent>`. The returned `Flow` SHALL be cold: calling `stream` SHALL NOT send a request, and each collection SHALL send one request. `LKAIChatStreamEvent` SHALL have the subclasses `TextDelta(text: String)` and `Finished(completion: LKAIChatCompletion)`. A successful collection SHALL emit the text pieces as `TextDelta` events in the order the provider produced them, then exactly one `Finished` event as the last event, and SHALL then complete without reading the rest of the response. `LKAIChatCompletion` SHALL carry `finishReason: LKAIFinishReason`, `usage: LKAIUsage?` and `respondingModel: String?`, and `LKAIFinishReason` SHALL have the entries `COMPLETED`, `MAX_OUTPUT_TOKENS` and `CONTEXT_WINDOW_EXCEEDED`, in this order.

#### Scenario: Calling stream does not send a request

- **GIVEN** a client of this library whose engine records every request it receives
- **WHEN** `stream` is called with a valid request and the returned `Flow` is not collected
- **THEN** the engine receives no request

#### Scenario: Each collection sends one request

- **GIVEN** a client of this library whose engine answers every request with a complete stream
- **WHEN** the `Flow` returned by one call to `stream` is collected twice
- **THEN** the engine receives two requests

#### Scenario: Emit text pieces then one finish event

- **GIVEN** a client of this library whose engine answers with a stream that delivers the text pieces `Hel` and `lo` and then reports a complete answer
- **WHEN** the stream is collected into a list
- **THEN** the list is `TextDelta("Hel")`, `TextDelta("lo")`, then one `Finished` whose finish reason is `COMPLETED`

#### Scenario: List the finish reasons

- **GIVEN** the enum `LKAIFinishReason`
- **WHEN** the names of its `entries` are read
- **THEN** they are `COMPLETED`, `MAX_OUTPUT_TOKENS` and `CONTEXT_WINDOW_EXCEEDED`, in this order

---
### Requirement: Kotlin non-streaming call

`LKAIChatClient` SHALL provide `suspend fun invoke(request: LKAIChatRequest): LKAIChatResponse` with a default implementation that collects `stream(request)`, concatenates the text of every `TextDelta` in order, and returns `LKAIChatResponse(text, completion)` when it receives the `Finished` event. When the stream completes without a `Finished` event, `invoke` SHALL throw `LKAIException.InvalidResponse` whose `reason` is `Stream ended before a finish event`. Any `LKAIException` that the stream throws, including `LKAIException.Refused`, SHALL propagate from `invoke` unchanged, without returning the text received before it.

#### Scenario: Concatenate the streamed text

- **GIVEN** a client whose stream emits `TextDelta("Hel")`, `TextDelta("lo")` and a `Finished` with finish reason `COMPLETED`
- **WHEN** `invoke` is called
- **THEN** it returns a response whose `text` is `Hello` and whose completion has finish reason `COMPLETED`

#### Scenario: Ignore events after the finish event

- **GIVEN** a test double of `LKAIChatClient` whose stream emits `TextDelta("A")`, a `Finished` with finish reason `COMPLETED`, then `TextDelta("B")`
- **WHEN** `invoke` is called through the default implementation
- **THEN** it returns a response whose `text` is `A`

#### Scenario: A stream that ends without a finish event

- **GIVEN** a test double of `LKAIChatClient` whose stream emits `TextDelta("Hel")` and then completes
- **WHEN** `invoke` is called through the default implementation
- **THEN** it throws `LKAIException.InvalidResponse` whose `reason` is `Stream ended before a finish event`

#### Scenario: A refusal after some text

- **GIVEN** a client of this library whose engine answers with a stream that delivers the text `Sure` and then reports a refusal
- **WHEN** `invoke` is called
- **THEN** it throws `LKAIException.Refused`

---
### Requirement: Kotlin error kinds and retryability

Every failure of a call SHALL be thrown as a subclass of the abstract class `LKAIException`, which extends `Exception`, except for cancellation as defined in "Kotlin cancellation". The constructor of `LKAIException` SHALL be `internal`, so that code outside the library cannot add subclasses and a `when` over the kinds requires an `else` branch. The library SHALL provide the following public subclasses, each with a public constructor, and each SHALL report `isRetryable` as listed. `LKAIChatStreamEvent` SHALL likewise be an abstract class with an `internal` constructor.

| Kind | Properties | `isRetryable` |
| ---- | ---------- | ------------- |
| `LKAIException.InvalidApiKey` | none | `false` |
| `LKAIException.PermissionDenied` | none | `false` |
| `LKAIException.RateLimited` | `retryAfter: kotlin.time.Duration?` | `true` |
| `LKAIException.QuotaExceeded` | none | `false` |
| `LKAIException.ServiceUnavailable` | `statusCode: Int`, `retryAfter: kotlin.time.Duration?` | `true` |
| `LKAIException.InvalidRequest` | `developerMessage: String?` | `false` |
| `LKAIException.Refused` | `detail: String?` | `false` |
| `LKAIException.Transport` | `cause: Throwable` (the `Throwable.cause`) | `true` |
| `LKAIException.InvalidResponse` | `reason: String` | `false` |

#### Scenario: Report retryability of each kind

- **GIVEN** one instance of each kind listed in the table
- **WHEN** `isRetryable` is read on each
- **THEN** the values are as listed in the table

#### Scenario: Catch every kind through the base class

- **GIVEN** a client of this library whose engine answers with status 401 and the body `not json`
- **WHEN** the stream is collected inside `try { } catch (e: LKAIException) { }`
- **THEN** the catch block receives an `LKAIException.InvalidApiKey`

---
### Requirement: Kotlin default HTTP status classification

When a provider cannot classify a response whose status code is outside 200 to 299, the client SHALL classify it by status code: 401 is `InvalidApiKey`, 402 is `QuotaExceeded`, 403 is `PermissionDenied`, 429 is `RateLimited`, any other 4xx is `InvalidRequest` with a `null` `developerMessage`, any 5xx is `ServiceUnavailable` with that status code, and any other status code is `InvalidResponse` whose `reason` is `Unexpected HTTP status <code>`. For 429 and 5xx, `retryAfter` SHALL be the number of seconds in the `retry-after` header when the header value consists only of the ASCII digits `0` to `9`, has at least one digit and fits in a 64-bit signed integer; otherwise `retryAfter` SHALL be `null`.

#### Scenario: Classify status codes without a provider error body

- **GIVEN** a client of this library whose engine answers with the status code and `retry-after` header listed and the body `not json`
- **WHEN** the stream is collected
- **THEN** the collection fails with the kind listed

##### Example: status codes

| Status | `retry-after` | Kind |
| ------ | ------------- | ---- |
| 401 | none | `InvalidApiKey` |
| 402 | none | `QuotaExceeded` |
| 403 | none | `PermissionDenied` |
| 404 | none | `InvalidRequest` with `developerMessage` `null` |
| 429 | `7` | `RateLimited` with `retryAfter` 7 seconds |
| 429 | `+7` | `RateLimited` with `retryAfter` `null` |
| 429 | `Wed, 21 Oct 2026 07:28:00 GMT` | `RateLimited` with `retryAfter` `null` |
| 503 | `30` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` 30 seconds |
| 503 | `` (empty) | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` `null` |
| 302 | none | `InvalidResponse` with `reason` `Unexpected HTTP status 302` |

---
### Requirement: Kotlin unrecognized stream errors

When a provider reports an error event after the stream has started and the event maps to no known kind, the client SHALL throw `LKAIException.InvalidResponse` whose `reason` is `Unrecognized stream error code <code>: <message>`, with `no message` in place of `<message>` when the event has no message, if the event carries an error code; and SHALL throw `LKAIException.ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` if the event carries no error code.

#### Scenario: Map stream errors that no rule recognizes

- **GIVEN** a client of this library whose engine answers with a stream that delivers the text `Hi` and then an error event that no rule of the provider recognizes, with the error code and message listed
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hi")` and the collection then fails as listed

##### Example: unrecognized error events

| Error code | Message | Failure |
| ---------- | ------- | ------- |
| `brand_new_error` | `Something new` | `InvalidResponse` with `reason` `Unrecognized stream error code brand_new_error: Something new` |
| `brand_new_error` | none | `InvalidResponse` with `reason` `Unrecognized stream error code brand_new_error: no message` |
| none | `Something` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |

---
### Requirement: Kotlin token usage

`LKAIUsage` SHALL have `inputTokens: Int` that includes tokens read from a cache, `outputTokens: Int` that includes reasoning tokens, `cachedInputTokens: Int?` and `reasoningOutputTokens: Int?`, where `null` means the provider did not report the value, not zero.

#### Scenario: Usage without cache or reasoning details

- **GIVEN** a client of this library whose engine answers with a stream that reports 10 input tokens and 5 output tokens and no cache or reasoning counts
- **WHEN** the stream is collected
- **THEN** the usage of the `Finished` event has `inputTokens` 10, `outputTokens` 5, `cachedInputTokens` `null` and `reasoningOutputTokens` `null`
