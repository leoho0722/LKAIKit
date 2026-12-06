## MODIFIED Requirements

### Requirement: Messages API request

`LKAnthropicClient` SHALL send every chat call, streaming or non-streaming, as a POST request to `https://api.anthropic.com/v1/messages` with the header `x-api-key` set to the configured API key, the header `anthropic-version` set to `2026-10-21`, and the header `content-type` set to `application/json`. The JSON body SHALL contain `model`, `max_tokens` set to the request's maximum number of output tokens, `messages` holding each message's role and text content in order, `stream` set to `true`, `system` only when the request has a system prompt, and `output_config` set to `{"effort": <effort>}` only when the request has an effort level, where `<effort>` is the level's name, which is `none` for `noReasoning`. The body SHALL NOT contain `temperature`, `top_p`, `top_k`, or `thinking`, and the request SHALL NOT contain an `anthropic-beta` header or a `fallbacks` field unless refusal fallback is enabled. The client SHALL send the effort level unchanged, also when the API does not accept that level for the requested model, and SHALL report the API's rejection through the error mapping requirement.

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
