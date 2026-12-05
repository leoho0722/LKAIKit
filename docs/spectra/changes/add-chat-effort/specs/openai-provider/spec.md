## MODIFIED Requirements

### Requirement: Responses API request

`LKOpenAIClient` SHALL send every chat call, streaming or non-streaming, as a POST request to `https://api.openai.com/v1/responses` with the header `Authorization` set to `Bearer ` followed by the configured API key and the header `content-type` set to `application/json`. The JSON body SHALL contain `model`, `input` holding one `{"role": <role>, "content": <text>}` object per message in order with the role `user` or `assistant`, `max_output_tokens` set to the request's maximum number of output tokens, `stream` set to `true`, `store` as the response storage requirement defines, `instructions` only when the request has a system prompt, and `reasoning` set to `{"effort": <effort>}` only when the request has an effort level, where `<effort>` is the level's name, which is `none` for `noReasoning`. The body SHALL NOT contain `temperature` or `top_p`, and `reasoning` SHALL NOT contain any field other than `effort`. The client SHALL send the maximum number of output tokens unchanged, also when it is below the API's documented minimum of 16, and SHALL send the effort level unchanged, also when the requested model does not accept that level; it SHALL report the API's rejection of either through the error mapping requirement.

#### Scenario: Send a request with a system prompt

- **GIVEN** an `LKOpenAIClient` configured with the API key `test-key` and the default response storage setting
- **WHEN** it sends a request with the model `gpt-6-luna`, the system prompt "Be brief.", the maximum output tokens 1024, and one user message "Hi"
- **THEN** the recorded request is a POST to `https://api.openai.com/v1/responses`
- **AND** its headers include `Authorization: Bearer test-key` and `content-type: application/json`
- **AND** its body, compared as a JSON value, equals `{"model":"gpt-6-luna","instructions":"Be brief.","input":[{"role":"user","content":"Hi"}],"max_output_tokens":1024,"stream":true,"store":false}`

#### Scenario: Omit the instructions field without a system prompt

- **GIVEN** an `LKOpenAIClient` configured with the API key `test-key`
- **WHEN** it sends a request without a system prompt
- **THEN** the recorded JSON body has no `instructions` key

#### Scenario: Send the conversation in order

- **GIVEN** an `LKOpenAIClient` configured with the API key `test-key`
- **WHEN** it sends a request whose messages are the user message "Hi", the assistant message "Hello!", and the user message "How are you?"
- **THEN** the `input` of the recorded JSON body equals `[{"role":"user","content":"Hi"},{"role":"assistant","content":"Hello!"},{"role":"user","content":"How are you?"}]`

#### Scenario: Send a maximum below the documented minimum unchanged

- **GIVEN** an `LKOpenAIClient` configured with the API key `test-key`
- **WHEN** it sends a request whose maximum output tokens is 8
- **THEN** the recorded JSON body has `max_output_tokens` equal to 8

#### Scenario: Send the effort level in the reasoning configuration

- **GIVEN** an `LKOpenAIClient` configured with the API key `test-key`
- **WHEN** it sends a request with the model `gpt-6-luna`, one user message "Hi", the maximum output tokens 1024, and an effort level
- **THEN** the recorded JSON body has `reasoning` equal to the value listed for that level

##### Example: effort levels

| Effort level | `reasoning` |
| ------------ | ----------- |
| `noReasoning` | `{"effort":"none"}` |
| `minimal` | `{"effort":"minimal"}` |
| `low` | `{"effort":"low"}` |
| `medium` | `{"effort":"medium"}` |
| `high` | `{"effort":"high"}` |
| `xhigh` | `{"effort":"xhigh"}` |
| `max` | `{"effort":"max"}` |

#### Scenario: Omit the reasoning configuration without an effort level

- **GIVEN** an `LKOpenAIClient` configured with the API key `test-key`
- **WHEN** it sends a request without an effort level
- **THEN** the recorded JSON body has no `reasoning` key

#### Scenario: Report an effort level the API rejects

- **GIVEN** an `LKOpenAIClient` configured with the API key `test-key` whose HTTP response is status 400 with the body `{"error":{"code":"unsupported_value","message":"Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model. Supported values are: 'none', 'low', 'medium', 'high', 'xhigh', and 'max'.","param":"reasoning.effort","type":"invalid_request_error"}}`
- **WHEN** it is called through the streaming call or the non-streaming call with a request whose model is `gpt-6-luna` and whose effort level is `minimal`
- **THEN** the recorded JSON body has `reasoning` equal to `{"effort":"minimal"}`
- **AND** the call fails with an invalid-request error whose message is `Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model. Supported values are: 'none', 'low', 'medium', 'high', 'xhigh', and 'max'.`
