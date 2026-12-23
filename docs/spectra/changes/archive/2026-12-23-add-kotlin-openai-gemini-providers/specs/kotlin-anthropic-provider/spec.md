## MODIFIED Requirements

### Requirement: Kotlin Anthropic client construction

The library SHALL provide `LKAnthropicClient(apiKey: String, engine: io.ktor.client.engine.HttpClientEngine)` in the package `io.github.leoho0722.lkaikit.anthropic`, implementing `LKAIChatClient`. The client SHALL use the engine as "Kotlin HTTP exchange" of kotlin-chat-client defines. The library SHALL NOT read the API key from anywhere other than the constructor argument and SHALL NOT persist it.

#### Scenario: Two clients with their own engines

- **GIVEN** two clients created with the API keys `key-a` and `key-b` and two recording engines `A` and `B`
- **WHEN** the stream of one request is collected on each client
- **THEN** engine `A` receives one request whose `x-api-key` is `key-a`
- **AND** engine `B` receives one request whose `x-api-key` is `key-b`

---
### Requirement: Kotlin Messages API request

When the stream of a valid request is collected, `LKAnthropicClient` SHALL send a POST request to `https://api.anthropic.com/v1/messages` with the header `x-api-key` set to the API key, the header `anthropic-version` set to `2026-10-21`, and the header `content-type` set to `application/json`. The JSON body SHALL contain `model`, `max_tokens` set to `maxOutputTokens`, `messages` holding each message's role (`user` or `assistant`) and text as `content` in order, `stream` set to `true`, `system` only when the request has a system prompt, and `output_config` set to `{"effort": <name>}` only when the request has an effort level. The body SHALL NOT contain `temperature`, `top_p`, `top_k`, `thinking` or `fallbacks`, and the request SHALL NOT contain an `anthropic-beta` header.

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
