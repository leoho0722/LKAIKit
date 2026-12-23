## MODIFIED Requirements

### Requirement: Error mapping

In this requirement, the blocked codes are `safety`, `jailbreak`, `prohibited_content`, `blocklist`, `recitation`, `language`, `spii`, `content_blocked`, `image_safety`, `image_prohibited_content`, `image_recitation`, and `image_other`, and the quota codes are `quota_exceeded` and `payment_required`.

`LKGeminiClient` SHALL classify an HTTP response whose status code is outside 200-299 by its JSON body, which comes in two formats. The Interactions format is a JSON object holding an `error` object whose `code` and `message`, when present, are strings or null. The Google generic format is a JSON object holding an `error` object whose `code` is a number, or a JSON array whose first element is such an object; within the `error` object, `message` and `status`, when present, are strings, and `details`, when present, is an array of objects whose `reason`, when present, is a string. For the Interactions format the client SHALL apply the first rule that matches: a blocked code in `error.code` SHALL be reported as refused with the code as detail; a quota code SHALL be reported as quota exceeded; and any other body whose status code the default HTTP status classification of the chat-client capability reports as invalid request SHALL be reported as invalid request carrying `error.message`. For the Google generic format the client SHALL apply the first rule that matches: an entry of `error.details` whose `reason` is `API_KEY_INVALID` SHALL be reported as invalid API key; and any other body whose status code the default HTTP status classification of the chat-client capability reports as invalid request SHALL be reported as invalid request carrying `error.message`. Every other response, including a body in neither format, SHALL fall back to the default HTTP status classification of the chat-client capability.

An `error` event SHALL be classified by the `code` of its `error` object: a blocked code as refused with the code as detail; `rate_limit_exceeded` and `too_many_requests` as rate limited with no retry delay; a quota code as quota exceeded; `api_error` as service unavailable with status 500, `bad_gateway` with status 502, `service_unavailable` with status 503, and `deadline_exceeded` and `gateway_timeout` with status 504, all with no retry delay because a stream carries no headers; `authentication` as invalid API key; `permission_denied` as permission denied; `invalid_request` as invalid request carrying the `message`; and, following the unrecognized stream errors requirement of the chat-client capability with `error.code` as the error code, any other code that is not null as an invalid-response error whose description contains the code and the `message`, and a null or absent code as service unavailable with status 500 and no retry delay. The data of an `error` event SHALL count as decodable when it is a JSON object holding an `error` object whose `code` and `message`, when present, are strings or null; any other data, including data without an `error` object, SHALL be reported as an invalid-response error.

#### Scenario: Classify HTTP error responses

- **GIVEN** an HTTP error response from the Interactions API
- **WHEN** an app awaits the non-streaming call
- **THEN** the call fails with the expected error for that response

##### Example: error responses

| Status | Body | Other response data | Expected error |
| ------ | ---- | ------------------- | -------------- |
| 400 | `{"error":{"message":"Input blocked: prohibited content.","code":"prohibited_content"}}` | none | refused, detail "prohibited_content" |
| 400 | `{"error":{"message":"The response was blocked.","code":"safety"}}` | none | refused, detail "safety" |
| 402 | `{"error":{"message":"Your Prepay credit balance is depleted.","code":"payment_required"}}` | none | quota exceeded |
| 429 | `{"error":{"message":"You have exceeded your daily quota.","code":"quota_exceeded"}}` | header `retry-after: 20` | quota exceeded |
| 429 | `{"error":{"message":"Rate limit exceeded. Please retry in 27s.","code":"too_many_requests"}}` | header `retry-after: 27` | rate limited, retry delay 27 seconds |
| 429 | `{"error":{"message":"Rate limit exceeded.","code":"rate_limit_exceeded"}}` | none | rate limited, no retry delay |
| 400 | `{"error":{"message":"max_output_tokens greater than 1048576 is not supported.","code":"invalid_request"}}` | none | invalid request, message "max_output_tokens greater than 1048576 is not supported." |
| 404 | `{"error":{"message":"Model 'gemini-0' not found.","code":"not_found"}}` | none | invalid request, message "Model 'gemini-0' not found." |
| 400 | `{"error":{"code":"invalid_request"}}` | none | invalid request without a message |
| 503 | `{"error":{"message":"This model is currently experiencing high demand.","code":"service_unavailable"}}` | header `retry-after: 5` | service unavailable, status 503, retry delay 5 seconds |
| 500 | `{"error":{"message":"An internal error has occurred.","code":"api_error"}}` | none | service unavailable, status 500, no retry delay |
| 400 | `[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"API_KEY_INVALID","domain":"googleapis.com"}]}}]` | none | invalid API key |
| 401 | `[{"error":{"code":401,"message":"API key not valid. Please pass a valid API key.","status":"UNAUTHENTICATED","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"ACCESS_TOKEN_TYPE_UNSUPPORTED"}]}}]` | none | invalid API key |
| 403 | `[{"error":{"code":403,"message":"Permission denied on the service.","status":"PERMISSION_DENIED","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"ACCESS_DENIED"}]}}]` | none | permission denied |
| 400 | `{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"API_KEY_INVALID"}]}}` | none | invalid API key |
| 400 | `[{"error":{"code":400,"message":"Request contains an invalid argument.","status":"INVALID_ARGUMENT"}}]` | none | invalid request, message "Request contains an invalid argument." |
| 400 | `[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT"}}]` | none | invalid request, message "API key not valid. Please pass a valid API key." |
| 400 | `{"error":{"code":400,"message":"User location is not supported for the API use.","status":"FAILED_PRECONDITION"}}` | none | invalid request, message "User location is not supported for the API use." |
| 400 | `[{"error":{"code":400,"status":"INVALID_ARGUMENT"}}]` | none | invalid request without a message |
| 502 | body is not JSON | none | service unavailable, status 502, no retry delay |

#### Scenario: Error event in the middle of a stream

- **GIVEN** an Interactions API stream that delivers the text delta "Hel", then an `error` event, and then an `interaction.completed` event with status `completed`
- **WHEN** an app iterates the streaming call
- **THEN** it receives text-delta "Hel"
- **AND** the stream then fails with the expected error for that event's data

##### Example: error event data

| `error` event data | Expected error |
| ------------------ | -------------- |
| `{"event_type":"error","error":{"code":"safety","message":"Blocked."}}` | refused, detail "safety" |
| `{"event_type":"error","error":{"code":"recitation","message":"Blocked."}}` | refused, detail "recitation" |
| `{"event_type":"error","error":{"code":"rate_limit_exceeded","message":"Rate limit exceeded."}}` | rate limited, no retry delay |
| `{"event_type":"error","error":{"code":"too_many_requests","message":"Too many requests."}}` | rate limited, no retry delay |
| `{"event_type":"error","error":{"code":"quota_exceeded","message":"Daily quota exceeded."}}` | quota exceeded |
| `{"event_type":"error","error":{"code":"api_error","message":"Internal error."}}` | service unavailable, status 500, no retry delay |
| `{"event_type":"error","error":{"code":"bad_gateway","message":"Bad gateway."}}` | service unavailable, status 502, no retry delay |
| `{"event_type":"error","error":{"code":"service_unavailable","message":"High demand."}}` | service unavailable, status 503, no retry delay |
| `{"event_type":"error","error":{"code":"gateway_timeout","message":"Deadline expired before operation could complete."}}` | service unavailable, status 504, no retry delay |
| `{"event_type":"error","error":{"code":"deadline_exceeded","message":"Deadline exceeded."}}` | service unavailable, status 504, no retry delay |
| `{"event_type":"error","error":{"code":"authentication","message":"API key not valid."}}` | invalid API key |
| `{"event_type":"error","error":{"code":"permission_denied","message":"Permission denied."}}` | permission denied |
| `{"event_type":"error","error":{"code":"invalid_request","message":"Invalid request."}}` | invalid request, message "Invalid request." |
| `{"event_type":"error","error":{"code":"new_unknown_code","message":"Something went wrong."}}` | invalid response whose description contains "new_unknown_code" and "Something went wrong." |
| `{"event_type":"error","error":{"code":null,"message":"Something went wrong."}}` | service unavailable, status 500, no retry delay |
| `{"event_type":"error","error":{}}` | service unavailable, status 500, no retry delay |
| `{"event_type":"error"}` | invalid response |
| `{"event_type":"error","error":{"code":500,"message":"Something went wrong."}}` | invalid response |
