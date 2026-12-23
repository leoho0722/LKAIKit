## MODIFIED Requirements

### Requirement: Codex error mapping

`LKOpenAICodexClient` SHALL classify an HTTP response whose status code is outside 200-299 by applying the first rule that matches: when the body is decodable as the openai-provider capability's "Error mapping" requirement defines and its `error.type` is `usage_limit_reached` or `usage_not_included`, the error SHALL be quota exceeded; when the body is decodable in that way and the openai-provider HTTP rules produce an error, the error SHALL be that error; when the body is a JSON object whose `detail` is a string, or a non-empty list of objects that each have a string `msg`, and the default HTTP status classification of the chat-client capability reports the status code as invalid request, the error SHALL be invalid request carrying the detail text. For a string, the detail text SHALL be the string. For a list, each item SHALL be written as its `loc` elements (strings or integers) joined with `.`, followed by `: ` and its `msg`, or as its `msg` alone when `loc` is missing or empty, and the items SHALL be joined with `; `; the other fields of an item, such as `input`, SHALL NOT appear in the error. Every other response SHALL fall back to the default HTTP status classification of the chat-client capability. An `error` event, and the `response.error` of a `response.failed` event, whose `code` is `usage_not_included` SHALL be quota exceeded; the `code` of an `error` event is read from either format that the openai-provider capability's "Error mapping" requirement defines. Every other `error` event and `response.failed` event SHALL be classified exactly as the openai-provider capability's "Error mapping" requirement defines for streams.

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
| 429 | `{"error":{"type":"usage_not_included","message":"Your plan does not include Codex."}}` | none | quota exceeded |
| 429 | `{"error":{"message":"You exceeded your current quota.","type":"insufficient_quota","code":"insufficient_quota"}}` | none | quota exceeded |
| 429 | `{"error":{"message":"Rate limit reached for requests","type":"requests","code":"rate_limit_exceeded"}}` | header `retry-after: 20` | rate limited, retry delay 20 seconds |
| 429 | `{"detail":"Too many requests."}` | header `retry-after: 20` | rate limited, retry delay 20 seconds |
| 503 | `{"detail":"Service unavailable."}` | header `retry-after: 5` | service unavailable, status 503, retry delay 5 seconds |
| 502 | body is not JSON | none | service unavailable, status 502, no retry delay |

#### Scenario: Error in the middle of a stream

- **GIVEN** a Codex stream that delivers the text delta "Hel" and then an `error` event or a `response.failed` event
- **WHEN** an app iterates the streaming call
- **THEN** it receives text-delta "Hel"
- **AND** the stream then fails with the expected error for that event

##### Example: stream errors

| Event | Error data | Expected error |
| ----- | ---------- | -------------- |
| `error` | `code` `rate_limit_exceeded`, `message` "Rate limit reached." | rate limited, no retry delay |
| `error` | `code` `usage_not_included`, `message` "Your plan does not include Codex." | quota exceeded |
| `response.failed` | `response.error` `{"code":"usage_not_included","message":"Your plan does not include Codex."}` | quota exceeded |
| `error` | nested `error` object `{"type":"invalid_request_error","code":"usage_not_included","message":"Your plan does not include Codex."}` | quota exceeded |
| `error` | nested `error` object `{"type":"insufficient_quota","code":"credit_balance_exhausted","message":"You have no credits remaining."}` | quota exceeded |
| `response.failed` | `response.error` `{"code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}` | invalid request, message "Your input exceeds the context window of this model." |
| `error` | `code` `usage_limit_reached`, `message` "The usage limit has been reached" | invalid response whose description contains "usage_limit_reached" and "The usage limit has been reached" |
| `response.failed` | `response.error` `{"code":"server_error","message":"The model failed to generate a response."}` | service unavailable, status 500, no retry delay |

---
### Requirement: Access token secrecy

`LKOpenAICodexClient` SHALL NOT include its access token or the account ID read from it in the text produced by `String(describing:)`, `String(reflecting:)`, or `dump(_:)` for the client, SHALL NOT include its access token in the description of any error it reports, and SHALL NOT include the account ID in the description of the error it reports for an HTTP 401 response, whose body text it does not keep. Its `String(describing:)` and `String(reflecting:)` text SHALL be `LKOpenAICodexClient()`, and its `Mirror` SHALL have no children.

#### Scenario: Describe a configured client

- **GIVEN** an `LKOpenAICodexClient` configured with the access token whose account ID is `acct-test-123` in the "access tokens" example of the access token claims requirement
- **WHEN** its `String(describing:)` text, its `String(reflecting:)` text, and its `dump(_:)` output are produced
- **THEN** the `String(describing:)` and `String(reflecting:)` texts are `LKOpenAICodexClient()`
- **AND** none of the three contains the token or `acct-test-123`
- **AND** the `String(describing:)` text of the error reported for an HTTP 401 response whose body is `{"detail":"Could not parse your authentication token: codex-secret-123."}` from a client configured with the access token `codex-secret-123` does not contain `codex-secret-123`
