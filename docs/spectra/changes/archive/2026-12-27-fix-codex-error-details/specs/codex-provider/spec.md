## MODIFIED Requirements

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
