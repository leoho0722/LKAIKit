## ADDED Requirements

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

## MODIFIED Requirements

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
