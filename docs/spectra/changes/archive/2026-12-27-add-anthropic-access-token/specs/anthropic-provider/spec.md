## ADDED Requirements

### Requirement: Access token authorization

An app SHALL be able to create an `LKAnthropicClient` from an access token, a `URLSession` and an optional refusal fallback setting. A client created from an access token SHALL send the header `Authorization` set to `Bearer`, one space and the access token, and SHALL NOT send the header `x-api-key`. Apart from this header, its requests, its stream mapping and its error mapping SHALL equal those of a client created from an API key. How the app created the client SHALL be the only thing that selects the header; the client SHALL NOT derive the kind of a credential from its text.

The client SHALL NOT include its access token in the text produced by `String(describing:)`, `String(reflecting:)`, or `dump(_:)` for the client, nor in the description of any error it reports. The client SHALL NOT renew the access token, SHALL NOT persist it, and SHALL NOT check when it expires; it SHALL report an access token that the API rejects through the error mapping requirement, like an API key that the API rejects.

#### Scenario: Send a request with an access token

- **GIVEN** an `LKAnthropicClient` created from the access token `test-token`
- **WHEN** it sends a request with the model `claude-opus-5-5`, the system prompt "Be brief.", the maximum output tokens 1024, and one user message "Hi"
- **THEN** the recorded request is a POST to `https://api.anthropic.com/v1/messages`
- **AND** its headers include `Authorization: Bearer test-token`, `anthropic-version: 2026-10-21`, and `content-type: application/json`
- **AND** it has no `x-api-key` header and no `anthropic-beta` header
- **AND** its body, compared as a JSON value, equals `{"model":"claude-opus-5-5","max_tokens":1024,"system":"Be brief.","messages":[{"role":"user","content":"Hi"}],"stream":true}`

#### Scenario: Select the header by how the client was created

- **GIVEN** an `LKAnthropicClient` created as listed from the credential listed
- **WHEN** it sends a valid request
- **THEN** the recorded request has the header listed
- **AND** it does not have the other header listed

##### Example: credential headers

| Created from | Credential | Header | Other header |
| ------------ | ---------- | ------ | ------------ |
| API key | `sk-ant-api03-test` | `x-api-key: sk-ant-api03-test` | `Authorization` |
| API key | `sk-ant-oat01-test` | `x-api-key: sk-ant-oat01-test` | `Authorization` |
| access token | `sk-ant-oat01-test` | `Authorization: Bearer sk-ant-oat01-test` | `x-api-key` |
| access token | `sk-ant-api03-test` | `Authorization: Bearer sk-ant-api03-test` | `x-api-key` |

#### Scenario: Send the fallback setting with an access token

- **GIVEN** an `LKAnthropicClient` created from the access token `test-token` with the automatic refusal fallback
- **WHEN** it sends a valid request
- **THEN** the recorded request has the headers `Authorization: Bearer test-token` and `anthropic-beta: server-side-fallback-2026-07-01`
- **AND** its body has `fallbacks` set to `"default"`

#### Scenario: Describe a client created from an access token

- **GIVEN** an `LKAnthropicClient` created from the access token `sk-ant-oat01-secret-123`
- **WHEN** its `String(describing:)` text, its `String(reflecting:)` text, and its `dump(_:)` output are produced
- **THEN** none of them contains `sk-ant-oat01-secret-123`

#### Scenario: Report an access token that the API rejects

- **GIVEN** an `LKAnthropicClient` created from the access token `sk-ant-oat01-secret-123`
- **WHEN** an app awaits the non-streaming call and the API answers with the status and body listed
- **THEN** the call fails with the expected error listed
- **AND** the `String(describing:)` and `String(reflecting:)` texts of the error do not contain `sk-ant-oat01-secret-123`

##### Example: rejected access tokens

| Status | Body | Expected error |
| ------ | ---- | -------------- |
| 401 | `{"type":"error","error":{"type":"authentication_error","message":"Token sk-ant-oat01-secret-123 has expired."}}` | invalid API key |
| 403 | `{"type":"error","error":{"type":"permission_error","message":"Token sk-ant-oat01-secret-123 has no access."}}` | permission denied |
| 400 | `{"type":"error","error":{"type":"invalid_request_error","message":"Token sk-ant-oat01-secret-123 is malformed."}}` | invalid request, message `Token [REDACTED] is malformed.` |

#### Scenario: Create the client from an access token through the umbrella module

- **GIVEN** a source file whose only LKAIKit-related import statement is `import LKAIKit`
- **WHEN** the file creates an `LKAnthropicClient` with an access token and a `URLSession` and assigns it to a value of type `any LKAIChatClientProtocol`
- **THEN** the file compiles without an `import LKAIAnthropic` or `import LKAICore` statement

## MODIFIED Requirements

### Requirement: Messages API request

`LKAnthropicClient` SHALL send every chat call, streaming or non-streaming, as a POST request to `https://api.anthropic.com/v1/messages` with the header that carries its credential, which is `x-api-key` set to the API key for a client created from an API key and is defined by the access token authorization requirement for a client created from an access token, the header `anthropic-version` set to `2026-10-21`, and the header `content-type` set to `application/json`. The JSON body SHALL contain `model`, `max_tokens` set to the request's maximum number of output tokens, `messages` holding each message's role and text content in order, `stream` set to `true`, `system` only when the request has a system prompt, and `output_config` set to `{"effort": <effort>}` only when the request has an effort level, where `<effort>` is the level's name, which is `none` for `noReasoning`. The body SHALL NOT contain `temperature`, `top_p`, `top_k`, or `thinking`, and the request SHALL NOT contain an `anthropic-beta` header or a `fallbacks` field unless refusal fallback is enabled. The client SHALL send the effort level unchanged, also when the API does not accept that level for the requested model, and SHALL report the API's rejection through the error mapping requirement.

#### Scenario: Send a request with a system prompt

- **GIVEN** an `LKAnthropicClient` configured with the API key `test-key`
- **WHEN** it sends a request with the model `claude-opus-5-5`, the system prompt "Be brief.", the maximum output tokens 1024, and one user message "Hi"
- **THEN** the recorded request is a POST to `https://api.anthropic.com/v1/messages`
- **AND** its headers include `x-api-key: test-key`, `anthropic-version: 2026-10-21`, and `content-type: application/json`
- **AND** its body, compared as a JSON value, equals `{"model":"claude-opus-5-5","max_tokens":1024,"system":"Be brief.","messages":[{"role":"user","content":"Hi"}],"stream":true}`

#### Scenario: Omit the system field without a system prompt

- **GIVEN** an `LKAnthropicClient` configured with the API key `test-key`
- **WHEN** it sends a request without a system prompt
- **THEN** the recorded JSON body has no `system` key

#### Scenario: Send the effort level in the output configuration

- **GIVEN** an `LKAnthropicClient` configured with the API key `test-key`
- **WHEN** it sends a request with the model `claude-opus-5-5`, one user message "Hi", the maximum output tokens 1024, and an effort level
- **THEN** the recorded JSON body has `output_config` equal to the value listed for that level
- **AND** the body has no `thinking` key and the request has no `anthropic-beta` header

##### Example: effort levels

| Effort level | `output_config` |
| ------------ | --------------- |
| `noReasoning` | `{"effort":"none"}` |
| `minimal` | `{"effort":"minimal"}` |
| `low` | `{"effort":"low"}` |
| `medium` | `{"effort":"medium"}` |
| `high` | `{"effort":"high"}` |
| `xhigh` | `{"effort":"xhigh"}` |
| `max` | `{"effort":"max"}` |

#### Scenario: Omit the output configuration without an effort level

- **GIVEN** an `LKAnthropicClient` configured with the API key `test-key`
- **WHEN** it sends a request without an effort level
- **THEN** the recorded JSON body has no `output_config` key

#### Scenario: Report an effort level the API rejects

- **GIVEN** an `LKAnthropicClient` whose HTTP response is status 400 with the body `{"type":"error","error":{"type":"invalid_request_error","message":"output_config.effort: Input should be 'low', 'medium', 'high', 'xhigh' or 'max'"},"request_id":"req_011ChieHBhu5RFD6GFNgpz8r"}`
- **WHEN** it is called through the streaming call or the non-streaming call with a request whose effort level is `noReasoning`
- **THEN** the recorded JSON body has `output_config` equal to `{"effort":"none"}`
- **AND** the call fails with an invalid-request error whose message is `output_config.effort: Input should be 'low', 'medium', 'high', 'xhigh' or 'max'`
