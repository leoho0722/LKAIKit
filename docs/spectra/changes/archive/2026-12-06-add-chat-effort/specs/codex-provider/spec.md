## MODIFIED Requirements

### Requirement: Codex Responses request

`LKOpenAICodexClient` SHALL send every chat call, streaming or non-streaming, as exactly one POST request to `https://chatgpt.com/backend-api/codex/responses`, and SHALL NOT send any other HTTP request, so it never refreshes the access token. The request SHALL carry the header `Authorization` set to `Bearer ` followed by the configured access token and the header `content-type` set to `application/json`. When the access token yields an account ID as the access token requirement defines, the request SHALL also carry the header `chatgpt-account-id` set to that account ID; otherwise it SHALL NOT carry that header. The request SHALL NOT carry the headers `originator`, `version`, `session-id`, or `OpenAI-Beta`. The JSON body SHALL be the body that the openai-provider capability's "Responses API request" requirement defines for the same chat request with response storage disabled, so it always carries `"store": false`, carries `instructions` only when the request has a system prompt, carries `reasoning` with only `effort` only when the request has an effort level, and carries the maximum number of output tokens and the effort level unchanged. The client SHALL send the effort level unchanged, also when the requested model does not accept that level, and SHALL report the API's rejection through the Codex error mapping requirement.

#### Scenario: Send a request with a system prompt

- **GIVEN** an `LKOpenAICodexClient` configured with the access token `codex-test-token`
- **WHEN** it sends a request with the model `gpt-6-luna`, the system prompt "Be brief.", the maximum output tokens 1024, and one user message "Hi"
- **THEN** the recorded requests are exactly one POST to `https://chatgpt.com/backend-api/codex/responses`
- **AND** its headers include `Authorization: Bearer codex-test-token` and `content-type: application/json`
- **AND** its headers include none of `chatgpt-account-id`, `originator`, `version`, `session-id`, and `OpenAI-Beta`
- **AND** its body, compared as a JSON value, equals `{"model":"gpt-6-luna","instructions":"Be brief.","input":[{"role":"user","content":"Hi"}],"max_output_tokens":1024,"stream":true,"store":false}`

#### Scenario: Send the conversation without a system prompt

- **GIVEN** an `LKOpenAICodexClient` configured with the access token `codex-test-token`
- **WHEN** it sends a request without a system prompt whose messages are the user message "Hi", the assistant message "Hello!", and the user message "How are you?", with the maximum output tokens 8
- **THEN** the recorded JSON body has no `instructions` key
- **AND** its `input` equals `[{"role":"user","content":"Hi"},{"role":"assistant","content":"Hello!"},{"role":"user","content":"How are you?"}]`
- **AND** its `max_output_tokens` equals 8 and its `store` is the JSON boolean `false`

#### Scenario: Send the account ID read from the access token

- **GIVEN** an `LKOpenAICodexClient` configured with an access token
- **WHEN** it sends a request
- **THEN** the recorded `chatgpt-account-id` header matches the expected value for that token

##### Example: account ID header

| Access token | `chatgpt-account-id` header |
| ------------ | --------------------------- |
| `eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDAsImh0dHBzOi8vYXBpLm9wZW5haS5jb20vYXV0aCI6eyJjaGF0Z3B0X2FjY291bnRfaWQiOiJhY2N0LXRlc3QtMTIzIn19.c2ln` (payload `{"exp":4102444800,"https://api.openai.com/auth":{"chatgpt_account_id":"acct-test-123"}}`) | `acct-test-123` |
| `eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln` (payload `{"exp":4102444800}`) | absent |
| `codex-test-token` | absent |

#### Scenario: Send the effort level in the reasoning configuration

- **GIVEN** an `LKOpenAICodexClient` configured with the access token `codex-test-token`
- **WHEN** it sends a request with the model `gpt-6-luna`, one user message "Hi", the maximum output tokens 1024, and the listed effort level
- **THEN** the recorded JSON body has `reasoning` as listed for that level
- **AND** its `store` is the JSON boolean `false`

##### Example: effort levels

| Effort level | `reasoning` |
| ------------ | ----------- |
| `noReasoning` | `{"effort":"none"}` |
| `low` | `{"effort":"low"}` |
| `max` | `{"effort":"max"}` |
| absent | no `reasoning` key |

#### Scenario: Report an effort level the API rejects

- **GIVEN** an `LKOpenAICodexClient` configured with the access token `codex-test-token` whose HTTP response is status 400 with the body `{"error":{"code":"unsupported_value","message":"Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model. Supported values are: 'none', 'low', 'medium', 'high', 'xhigh', and 'max'.","param":"reasoning.effort","type":"invalid_request_error"}}`
- **WHEN** it is called through the streaming call or the non-streaming call with a request whose model is `gpt-6-luna` and whose effort level is `minimal`
- **THEN** the recorded JSON body has `reasoning` equal to `{"effort":"minimal"}`
- **AND** the call fails with an invalid-request error whose message is `Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model. Supported values are: 'none', 'low', 'medium', 'high', 'xhigh', and 'max'.`
