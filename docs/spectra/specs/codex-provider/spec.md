# codex-provider Specification

## Purpose

The codex-provider capability defines how `LKOpenAICodexClient` fulfils the chat-client contract against the Codex Responses endpoint with a ChatGPT access token taken from the `auth.json` of the Codex CLI: the HTTP request it sends, what it reads from the access token, how it maps streamed events and errors, how it keeps the token out of diagnostic output, and that it stays available only inside the LKAIKit package, for `lkai` in CI and not for apps.

## Requirements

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


<!-- @trace
source: add-chat-effort
updated: 2026-12-06
code:
  - AGENTS.md
  - README.md
  - Sources/LKAIAnthropic/LKAnthropicClient.swift
  - Sources/LKAIAnthropic/LKAnthropicMessagesRequestBody.swift
  - Sources/LKAICore/Chat/LKAIChatRequest.swift
  - Sources/LKAICore/Chat/LKAIEffort.swift
  - Sources/LKAIGemini/LKGeminiInteractionsRequestBody.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientLiveTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift
  - Tests/LKAICoreTests/Chat/LKAIChatRequestTests.swift
  - Tests/LKAICoreTests/Chat/LKAIEffortTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientErrorTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientLiveTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift
  - docs/adding-a-provider.md
-->

---
### Requirement: Access token claims

`LKOpenAICodexAccessToken` SHALL read two values from an access token without validating its signature: the expiration, which is the payload's `exp` number interpreted as seconds since 1970-01-01T00:00:00Z, and the account ID, which is the `chatgpt_account_id` string inside the payload's `https://api.openai.com/auth` object. The payload SHALL be the second of the three parts that the token splits into at `.`, decoded as base64url without padding and then as a JSON object. When the token does not split into three parts, the payload cannot be decoded, or a value is absent or of another JSON type, that value SHALL be absent, and reading the token SHALL NOT fail. `String(describing:)`, `String(reflecting:)`, and `dump(_:)` of an `LKOpenAICodexAccessToken` SHALL contain neither the token nor the account ID.

#### Scenario: Read the expiration and the account ID

- **GIVEN** an access token
- **WHEN** `LKOpenAICodexAccessToken` reads it
- **THEN** its expiration and account ID are the expected values

##### Example: access tokens

| Access token | Expiration | Account ID |
| ------------ | ---------- | ---------- |
| `eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDAsImh0dHBzOi8vYXBpLm9wZW5haS5jb20vYXV0aCI6eyJjaGF0Z3B0X2FjY291bnRfaWQiOiJhY2N0LXRlc3QtMTIzIn19.c2ln` | 2100-01-01T00:00:00Z | `acct-test-123` |
| `eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln` (payload `{"exp":1}`) | 1970-01-01T00:00:01Z | absent |
| `eyJhbGciOiJub25lIn0.eyJodHRwczovL2FwaS5vcGVuYWkuY29tL2F1dGgiOnsiY2hhdGdwdF9hY2NvdW50X2lkIjoiYWNjdC10ZXN0LTEyMyJ9fQ.c2ln` (payload without `exp`) | absent | `acct-test-123` |
| `eyJhbGciOiJub25lIn0.eyJleHAiOiJzb29uIn0.c2ln` (payload `{"exp":"soon"}`) | absent | absent |
| `codex-test-token` | absent | absent |
| `a.%%%.b` | absent | absent |
| `eyJhbGciOiJub25lIn0.c2ln.c2ln` (payload is not JSON) | absent | absent |
| `eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDAsImh0dHBzOi8vYXBpLm9wZW5haS5jb20vYXV0aCI6eyJjaGF0Z3B0X2FjY291bnRfaWQiOiJhY2N0LXRlc3QtNDU2In0sIm5vdGUiOiI-YWE_In0.c2ln` (payload `{"exp":4102444800,"https://api.openai.com/auth":{"chatgpt_account_id":"acct-test-456"},"note":">aa?"}`, whose base64url text contains `-` and `_` and needs one `=` of padding) | 2100-01-01T00:00:00Z | `acct-test-456` |

#### Scenario: Describe the claims without the token

- **GIVEN** an `LKOpenAICodexAccessToken` read from the access token whose account ID is `acct-test-123` in the "access tokens" example
- **WHEN** its `String(describing:)` text, its `String(reflecting:)` text, and its `dump(_:)` output are produced
- **THEN** none of them contains the token or `acct-test-123`


<!-- @trace
source: add-codex-provider
updated: 2026-12-05
code:
  - .github/workflows/ci.yml
  - AGENTS.md
  - README.md
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIGemini/LKGeminiClient.swift
  - Sources/LKAIGemini/LKGeminiErrorBody.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAIClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexAccessToken.swift
  - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Sources/LKAITestSupport/LKAIMockHTTPClient.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTestSupport.swift
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIOpenAITests/LKAIServerSentEvent+OpenAIEvents.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientTestSupport.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexAccessTokenTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientStreamTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTestSupport.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift
  - Tests/LKAITestSupportTests/LKAIMockHTTPClientTests.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
### Requirement: Codex stream mapping

`LKOpenAICodexClient` SHALL map the streamed events of the Codex Responses endpoint exactly as the openai-provider capability's requirements "Stream text mapping", "Finish and refusal mapping", "Responding model", and "Usage mapping" define for `LKOpenAIClient`. The `response.metadata` event that the Codex endpoint sends SHALL produce no event.

#### Scenario: Map a stream recorded from the Codex endpoint

- **GIVEN** a stream with the events, in order: `response.created`; `response.in_progress`; `response.metadata`; `response.output_item.added`; `response.content_part.added`; `response.output_text.delta` with delta "OK"; `response.output_text.done`; `response.content_part.done`; `response.output_item.done`; `response.completed` whose response has the model `gpt-6-luna` and the usage `{"input_tokens":23,"input_tokens_details":{"cached_tokens":0},"output_tokens":5,"output_tokens_details":{"reasoning_tokens":0},"total_tokens":28}`
- **WHEN** an app iterates the streaming call
- **THEN** it receives text-delta "OK" and then a finished event whose finish reason is completed, whose responding model is `gpt-6-luna`, and whose usage is total input 23, cached input 0, total output 5, reasoning output 0

#### Scenario: Map an answer that reached the output limit

- **GIVEN** a stream with the events `response.created`, `response.in_progress`, `response.metadata`, and `response.incomplete` whose `incomplete_details.reason` is `max_output_tokens`
- **WHEN** an app awaits the non-streaming call
- **THEN** the result's text is empty and its finish reason is max output tokens


<!-- @trace
source: add-codex-provider
updated: 2026-12-05
code:
  - .github/workflows/ci.yml
  - AGENTS.md
  - README.md
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIGemini/LKGeminiClient.swift
  - Sources/LKAIGemini/LKGeminiErrorBody.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAIClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexAccessToken.swift
  - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Sources/LKAITestSupport/LKAIMockHTTPClient.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTestSupport.swift
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIOpenAITests/LKAIServerSentEvent+OpenAIEvents.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientTestSupport.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexAccessTokenTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientStreamTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTestSupport.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift
  - Tests/LKAITestSupportTests/LKAIMockHTTPClientTests.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
### Requirement: Codex error mapping

`LKOpenAICodexClient` SHALL classify an HTTP response whose status code is outside 200-299 by applying the first rule that matches: when the body is decodable as the openai-provider capability's "Error mapping" requirement defines and its `error.type` is `usage_limit_reached`, the error SHALL be quota exceeded; when the body is decodable in that way and its `error.type` is `usage_not_included` and the status code is not 401, the error SHALL be invalid request carrying the plan text; when the body is decodable in that way and the openai-provider HTTP rules produce an error, the error SHALL be that error; when the body is a JSON object whose `detail` is a string, or a non-empty list of objects that each have a string `msg`, and the default HTTP status classification of the chat-client capability reports the status code as invalid request, the error SHALL be invalid request carrying the detail text; when the body is a JSON object whose `detail` is an object with a string `code` that is not blank, and the status code is 402 or 403 or the default HTTP status classification reports it as invalid request, the error SHALL be invalid request carrying that `code`; when the body is decodable as the openai-provider capability's "Error mapping" requirement defines, its `error.code` is not blank, and the status code is 402 or 403, the error SHALL be invalid request carrying that `error.code`, followed by `: ` and the error's `message` when `message` is present and not blank. The plan text SHALL be `usage_not_included` followed by `: ` and the error's `message`, or `usage_not_included` alone when `message` is missing or blank. For a string `detail`, the detail text SHALL be the string. For a list, each item SHALL be written as its `loc` elements (strings or integers) joined with `.`, followed by `: ` and its `msg`, or as its `msg` alone when `loc` is missing or empty, and the items SHALL be joined with `; `; the other fields of an item, such as `input`, SHALL NOT appear in the error. The fields of a `detail` object other than `code` SHALL NOT appear in the error. Every other response SHALL fall back to the default HTTP status classification of the chat-client capability. An `error` event, and the `response.error` of a `response.failed` event, whose `code` is `usage_not_included` SHALL be invalid request carrying the plan text; the `code` of an `error` event is read from either format that the openai-provider capability's "Error mapping" requirement defines. Every other `error` event and `response.failed` event SHALL be classified exactly as the openai-provider capability's "Error mapping" requirement defines for streams.

#### Scenario: Classify HTTP error responses

- **GIVEN** an HTTP error response from the Codex Responses endpoint
- **WHEN** an app awaits the non-streaming call
- **THEN** the call fails with the expected error for that response

##### Example: error responses

| Status | Body | Other response data | Expected error |
| ------ | ---- | ------------------- | -------------- |
| 400 | `{"detail":"Store must be set to false"}` | none | invalid request, message "Store must be set to false" |
| 400 | `{"detail":"The 'gpt-0' model is not supported when using Codex with a ChatGPT account.","error":{"type":"invalid_request_error","code":"model_not_found","message":"The 'gpt-0' model is not supported when using Codex with a ChatGPT account.","subreason":"model_not_in_accessible_catalog"}}` | none | invalid request, message "The 'gpt-0' model is not supported when using Codex with a ChatGPT account." |
| 400 | `{"error":{"message":"Invalid 'max_output_tokens': integer below minimum value. Expected a value >= 16, but got 8 instead.","type":"invalid_request_error","param":"max_output_tokens","code":"integer_below_min_value"}}` | none | invalid request, message "Invalid 'max_output_tokens': integer below minimum value. Expected a value >= 16, but got 8 instead." |
| 422 | `{"detail":[{"type":"missing","loc":["body","input"],"msg":"Field required","input":null}]}` | none | invalid request, message "body.input: Field required" |
| 422 | `{"detail":[{"loc":["body","input",0,"content"],"msg":"Field required"},{"loc":[],"msg":"Input should be a valid dictionary"}]}` | none | invalid request, message "body.input.0.content: Field required; Input should be a valid dictionary" |
| 422 | `{"detail":[{"loc":["body","input"]}]}` | none | invalid request, no message |
| 401 | `{"detail":"Could not parse your authentication token. Please try signing in again."}` | none | invalid API key |
| 403 | `{"detail":"Forbidden."}` | none | permission denied |
| 429 | `{"error":{"type":"usage_limit_reached","message":"The usage limit has been reached","plan_type":"plus","resets_at":1797048172,"limit_window_minutes":10080}}` | header `retry-after: 20` | quota exceeded |
| 429 | `{"error":{"type":"usage_not_included","message":"Your plan does not include Codex."}}` | none | invalid request, message "usage_not_included: Your plan does not include Codex." |
| 429 | `{"error":{"message":"You exceeded your current quota.","type":"insufficient_quota","code":"insufficient_quota"}}` | none | quota exceeded |
| 429 | `{"error":{"message":"Rate limit reached for requests","type":"requests","code":"rate_limit_exceeded"}}` | header `retry-after: 20` | rate limited, retry delay 20 seconds |
| 429 | `{"detail":"Too many requests."}` | header `retry-after: 20` | rate limited, retry delay 20 seconds |
| 503 | `{"detail":"Service unavailable."}` | header `retry-after: 5` | service unavailable, status 503, retry delay 5 seconds |
| 502 | body is not JSON | none | service unavailable, status 502, no retry delay |
| 429 | `{"error":{"type":"usage_not_included"}}` | header `retry-after: 20` | invalid request, message "usage_not_included" |
| 429 | `{"error":{"type":"usage_not_included","message":" "}}` | none | invalid request, message "usage_not_included" |
| 403 | `{"detail":{"code":"invalid_workspace_selected"}}` | none | invalid request, message "invalid_workspace_selected" |
| 402 | `{"detail":{"code":"deactivated_workspace"}}` | none | invalid request, message "deactivated_workspace" |
| 404 | `{"detail":{"code":"page_not_found","retryable":false}}` | none | invalid request, message "page_not_found" |
| 403 | `{"detail":{"reason":"unknown"}}` | none | permission denied |
| 403 | `{"detail":{"code":" "}}` | none | permission denied |
| 401 | `{"detail":{"code":"token_expired"}}` | none | invalid API key |
| 429 | `{"detail":{"code":"too_many_requests"}}` | header `retry-after: 20` | rate limited, retry delay 20 seconds |
| 503 | `{"detail":{"code":"overloaded"}}` | header `retry-after: 5` | service unavailable, status 503, retry delay 5 seconds |
| 401 | `{"error":{"type":"usage_not_included","message":"Account acct-1 has no plan."}}` | none | invalid API key |
| 429 | `{"error":{"type":"requests","code":"usage_not_included"}}` | none | rate limited, no retry delay |
| 403 | `{"detail":{"code":"invalid_workspace_selected"},"error":{"message":"Forbidden."}}` | none | invalid request, message "invalid_workspace_selected" |
| 403 | `{"error":{"message":null,"type":null,"code":"invalid_workspace_selected","param":null},"status":403}` | none | invalid request, message "invalid_workspace_selected" |
| 403 | `{"error":{"code":"codex_workspace_access_denied","message":"Ask your administrator."}}` | none | invalid request, message "codex_workspace_access_denied: Ask your administrator." |
| 402 | `{"error":{"code":"deactivated_workspace"}}` | none | invalid request, message "deactivated_workspace" |
| 403 | `{"detail":"Forbidden.","error":{"code":"invalid_workspace_selected"}}` | none | invalid request, message "invalid_workspace_selected" |
| 403 | `{"detail":{"code":"codex_workspace_access_denied"},"error":{"code":"invalid_workspace_selected"}}` | none | invalid request, message "codex_workspace_access_denied" |
| 403 | `{"error":{"code":" ","message":"Forbidden."}}` | none | permission denied |
| 402 | `{"error":{"code":"credit_balance_exhausted","message":"You have no credits remaining."}}` | none | quota exceeded |
| 403 | `{"error":{"type":"usage_limit_reached","code":"workspace_limit"}}` | none | quota exceeded |
| 403 | `{"error":{"code":"cyber_policy","message":"Blocked."}}` | none | refused, detail "cyber_policy" |
| 401 | `{"error":{"code":"token_expired","message":"Account acct-1 must sign in again."}}` | none | invalid API key |

#### Scenario: Error in the middle of a stream

- **GIVEN** a Codex stream that delivers the text delta "Hel" and then an `error` event or a `response.failed` event
- **WHEN** an app iterates the streaming call
- **THEN** it receives text-delta "Hel"
- **AND** the stream then fails with the expected error for that event

##### Example: stream errors

| Event | Error data | Expected error |
| ----- | ---------- | -------------- |
| `error` | `code` `rate_limit_exceeded`, `message` "Rate limit reached." | rate limited, no retry delay |
| `error` | `code` `usage_not_included`, `message` "Your plan does not include Codex." | invalid request, message "usage_not_included: Your plan does not include Codex." |
| `response.failed` | `response.error` `{"code":"usage_not_included","message":"Your plan does not include Codex."}` | invalid request, message "usage_not_included: Your plan does not include Codex." |
| `error` | nested `error` object `{"type":"invalid_request_error","code":"usage_not_included","message":"Your plan does not include Codex."}` | invalid request, message "usage_not_included: Your plan does not include Codex." |
| `error` | nested `error` object `{"type":"insufficient_quota","code":"credit_balance_exhausted","message":"You have no credits remaining."}` | quota exceeded |
| `response.failed` | `response.error` `{"code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}` | invalid request, message "Your input exceeds the context window of this model." |
| `error` | `code` `usage_limit_reached`, `message` "The usage limit has been reached" | invalid response whose description contains "usage_limit_reached" and "The usage limit has been reached" |
| `response.failed` | `response.error` `{"code":"server_error","message":"The model failed to generate a response."}` | service unavailable, status 500, no retry delay |
| `response.failed` | `response.error` `{"code":"usage_not_included"}` | invalid request, message "usage_not_included" |
| `error` | nested `error` object `{"type":"usage_not_included","message":"Your plan does not include Codex."}` | service unavailable, status 500, no retry delay |

#### Scenario: Redact an access token echoed in a plan or workspace error

- **GIVEN** a client created with the access token `test-secret-123`
- **AND** an HTTP error response whose plan message, `detail` code, or `error` message contains `test-secret-123`
- **WHEN** an app awaits the non-streaming call
- **THEN** the call fails with invalid request whose message has `[REDACTED]` in place of the access token
- **AND** the error is not retryable

##### Example: echoed access tokens

| Status | Body | Expected message |
| ------ | ---- | ---------------- |
| 429 | `{"error":{"type":"usage_not_included","message":"Token test-secret-123 has no plan."}}` | "usage_not_included: Token [REDACTED] has no plan." |
| 403 | `{"detail":{"code":"denied_test-secret-123"}}` | "denied_[REDACTED]" |
| 403 | `{"error":{"code":"denied","message":"Token test-secret-123 is not allowed."}}` | "denied: Token [REDACTED] is not allowed." |


<!-- @trace
source: fix-codex-error-details
updated: 2026-12-27
code:
  - docs/adding-a-provider.md
  - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
-->

---
### Requirement: Access token secrecy

`LKOpenAICodexClient` SHALL NOT include its access token or the account ID read from it in the text produced by `String(describing:)`, `String(reflecting:)`, or `dump(_:)` for the client, SHALL NOT include its access token in the description of any error it reports, and SHALL NOT include the account ID in the description of the error it reports for an HTTP 401 response, whose body text it does not keep. Its `String(describing:)` and `String(reflecting:)` text SHALL be `LKOpenAICodexClient()`, and its `Mirror` SHALL have no children.

#### Scenario: Describe a configured client

- **GIVEN** an `LKOpenAICodexClient` configured with the access token whose account ID is `acct-test-123` in the "access tokens" example of the access token claims requirement
- **WHEN** its `String(describing:)` text, its `String(reflecting:)` text, and its `dump(_:)` output are produced
- **THEN** the `String(describing:)` and `String(reflecting:)` texts are `LKOpenAICodexClient()`
- **AND** none of the three contains the token or `acct-test-123`
- **AND** the `String(describing:)` text of the error reported for an HTTP 401 response whose body is `{"detail":"Could not parse your authentication token: codex-secret-123."}` from a client configured with the access token `codex-secret-123` does not contain `codex-secret-123`


<!-- @trace
source: fix-provider-error-details
updated: 2026-12-23
code:
  - AGENTS.md
  - Sources/LKAIAnthropic/LKAnthropicClient.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/Chat/LKAIServerSentEventChatStreaming.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIGemini/LKGeminiClient.swift
  - Sources/LKAIGemini/LKGeminiGoogleErrorBody.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIOpenAI/LKOpenAIClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
  - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift
  - Tests/LKAICoreTests/Chat/LKAIServerSentEventChatStreamingTests.swift
  - Tests/LKAICoreTests/Networking/LKAIAPIKeyTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - docs/adding-a-provider.md
  - kotlin/README.md
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIApiKey.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiGoogleErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiInteractionsApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIResponsesApi.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIFakeChatClient.kt
tests:
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAICredentialRedactionTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/gemini/LKGeminiClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/openai/LKOpenAIClientErrorTest.kt
-->

---
### Requirement: Availability inside the package only

`LKOpenAICodexClient`, `LKOpenAICodexAccessToken`, and every other type that serves only this capability SHALL be declared with at most `package` access and SHALL have no `public` declaration, so code in the LKAIKit package, such as `lkai`, can create the client, and an app that depends on the `LKAIKit` library product cannot refer to it. Code in the package SHALL be able to create an `LKOpenAICodexClient` from an access token and a `URLSession` and use it as a value of type `any LKAIChatClientProtocol`.

#### Scenario: Keep the Codex types out of the public API

- **GIVEN** the source files of the `LKAIOpenAI` target whose names start with `LKOpenAICodex`
- **WHEN** their declarations are listed, excluding documentation comments
- **THEN** none of them contains the `public` modifier

#### Scenario: Create the client inside the package

- **GIVEN** a source file of the `LKAIKitCLI` target whose only LKAIKit-related import statement is `import LKAIKit`
- **WHEN** the file creates an `LKOpenAICodexClient` with an access token and a `URLSession` and assigns it to a value of type `any LKAIChatClientProtocol`
- **THEN** the file compiles

<!-- @trace
source: add-codex-provider
updated: 2026-12-05
code:
  - .github/workflows/ci.yml
  - AGENTS.md
  - README.md
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIGemini/LKGeminiClient.swift
  - Sources/LKAIGemini/LKGeminiErrorBody.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAIClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexAccessToken.swift
  - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Sources/LKAITestSupport/LKAIMockHTTPClient.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTestSupport.swift
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIOpenAITests/LKAIServerSentEvent+OpenAIEvents.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientTestSupport.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexAccessTokenTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientStreamTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTestSupport.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift
  - Tests/LKAITestSupportTests/LKAIMockHTTPClientTests.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->