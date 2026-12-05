## MODIFIED Requirements

### Requirement: Interactions API request

`LKGeminiClient` SHALL send every chat call, streaming or non-streaming, as a POST request to `https://generativelanguage.googleapis.com/v1/interactions` with the header `x-goog-api-key` set to the configured API key and the header `content-type` set to `application/json`. The JSON body SHALL contain `model`, `input` holding one step per message in order, `generation_config` holding `max_output_tokens` set to the request's maximum number of output tokens and, only when the request has an effort level, `thinking_level` set to the level's name, which is `none` for `noReasoning`, `stream` set to `true`, `store` as the response storage requirement defines, and `system_instruction` set to the system prompt text only when the request has a system prompt. `generation_config` SHALL hold no other field. Each step SHALL be `{"type": <type>, "content": [{"type": "text", "text": <text>}]}`, whose type is `user_input` for a user message and `model_output` for an assistant message. The body SHALL NOT contain `temperature`, `top_p`, `top_k`, or `thinking_budget`. The client SHALL send the effort level unchanged, also when the API does not accept that level or the requested model does not support it, and SHALL report the API's rejection through the error mapping requirement.

#### Scenario: Send a request with a system prompt

- **GIVEN** an `LKGeminiClient` configured with the API key `test-key` and the default response storage setting
- **WHEN** it sends a request with the model `gemini-3.5-flash-lite`, the system prompt "Be brief.", the maximum output tokens 1024, and one user message "Hi"
- **THEN** the recorded request is a POST to `https://generativelanguage.googleapis.com/v1/interactions`
- **AND** its headers include `x-goog-api-key: test-key` and `content-type: application/json`
- **AND** its body, compared as a JSON value, equals `{"model":"gemini-3.5-flash-lite","system_instruction":"Be brief.","input":[{"type":"user_input","content":[{"type":"text","text":"Hi"}]}],"generation_config":{"max_output_tokens":1024},"stream":true,"store":false}`

#### Scenario: Omit the system instruction without a system prompt

- **GIVEN** an `LKGeminiClient` configured with the API key `test-key`
- **WHEN** it sends a request without a system prompt
- **THEN** the recorded JSON body has no `system_instruction` key

#### Scenario: Send the conversation in order

- **GIVEN** an `LKGeminiClient` configured with the API key `test-key`
- **WHEN** it sends a request whose messages are the user message "Hi", the assistant message "Hello!", and the user message "How are you?"
- **THEN** the `input` of the recorded JSON body equals `[{"type":"user_input","content":[{"type":"text","text":"Hi"}]},{"type":"model_output","content":[{"type":"text","text":"Hello!"}]},{"type":"user_input","content":[{"type":"text","text":"How are you?"}]}]`

#### Scenario: Send the effort level as the thinking level

- **GIVEN** an `LKGeminiClient` configured with the API key `test-key`
- **WHEN** it sends a request with the model `gemini-3.5-flash-lite`, one user message "Hi", the maximum output tokens 1024, and an effort level
- **THEN** the recorded JSON body has `generation_config` equal to the value listed for that level

##### Example: effort levels

| Effort level | `generation_config` |
| ------------ | ------------------- |
| `noReasoning` | `{"max_output_tokens":1024,"thinking_level":"none"}` |
| `minimal` | `{"max_output_tokens":1024,"thinking_level":"minimal"}` |
| `low` | `{"max_output_tokens":1024,"thinking_level":"low"}` |
| `medium` | `{"max_output_tokens":1024,"thinking_level":"medium"}` |
| `high` | `{"max_output_tokens":1024,"thinking_level":"high"}` |
| `xhigh` | `{"max_output_tokens":1024,"thinking_level":"xhigh"}` |
| `max` | `{"max_output_tokens":1024,"thinking_level":"max"}` |

#### Scenario: Omit the thinking level without an effort level

- **GIVEN** an `LKGeminiClient` configured with the API key `test-key`
- **WHEN** it sends a request with the maximum output tokens 1024 and without an effort level
- **THEN** the recorded JSON body has `generation_config` equal to `{"max_output_tokens":1024}`

#### Scenario: Report an effort level the API rejects

- **GIVEN** an `LKGeminiClient` whose HTTP response is status 400 with the body listed for an effort level
- **WHEN** it is called through the streaming call or the non-streaming call with a request that has that effort level
- **THEN** the call fails with an invalid-request error carrying the listed message

##### Example: rejected effort levels

| Effort level | Response body | Expected message |
| ------------ | ------------- | ---------------- |
| `noReasoning` | `{"error":{"message":"The value 'none' is not supported for 'generation_config.thinking_level'. Supported values: 'minimal', 'low', 'medium', 'high', 'xhigh'.","code":"invalid_request"}}` | `The value 'none' is not supported for 'generation_config.thinking_level'. Supported values: 'minimal', 'low', 'medium', 'high', 'xhigh'.` |
| `xhigh` | `{"error":{"message":"Thinking level THINKING_LEVEL_XHIGH is not supported for this model. Please retry with other thinking level.","code":"invalid_request"}}` | `Thinking level THINKING_LEVEL_XHIGH is not supported for this model. Please retry with other thinking level.` |
