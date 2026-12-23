## MODIFIED Requirements

### Requirement: Kotlin Gemini error mapping

In this requirement, the blocked codes are `safety`, `jailbreak`, `prohibited_content`, `blocklist`, `recitation`, `language`, `spii`, `content_blocked`, `image_safety`, `image_prohibited_content`, `image_recitation` and `image_other`, and the quota codes are `quota_exceeded` and `payment_required`.

For a response whose status code is outside 200 to 299, `LKGeminiClient` SHALL classify the body that "Kotlin HTTP exchange" of kotlin-chat-client reads. The body has one of two formats. The Interactions format is a JSON object with an `error` object whose `code` and `message` are each a string, `null` or omitted. The Google generic format is a JSON object with an `error` object whose `code` is an integer, or a JSON array whose first element is such an object.

1. In the Interactions format, a blocked code in `error.code` is `Refused` whose `detail` is the code.
2. In the Interactions format, a quota code in `error.code` is `QuotaExceeded`.
3. In the Interactions format, a status code that the default HTTP status classification of kotlin-chat-client reports as `InvalidRequest` is `InvalidRequest` whose `developerMessage` is `error.message`.
4. In the Google generic format, an array `error.details` with an entry that is an object whose `reason` is the string `API_KEY_INVALID` is `InvalidApiKey`; the client SHALL skip entries of any other shape.
5. In the Google generic format, a status code that the default HTTP status classification reports as `InvalidRequest` is `InvalidRequest` whose `developerMessage` is `error.message`, or `null` when `error.message` is not a string.
6. Every other response, including a body in neither format, follows the default HTTP status classification.

The `error` object of an `error` event SHALL be classified by its `code` as listed, with no retry delay. An `error` object whose `code` or `message` is present and is neither a string nor `null` is malformed as "Kotlin Gemini stream parsing" defines.

| `error.code` | Kind |
| ------------ | ---- |
| a blocked code | `Refused` with `detail` = the code |
| a quota code | `QuotaExceeded` |
| `rate_limit_exceeded`, `too_many_requests` | `RateLimited` |
| `api_error` | `ServiceUnavailable` with `statusCode` 500 |
| `bad_gateway` | `ServiceUnavailable` with `statusCode` 502 |
| `service_unavailable` | `ServiceUnavailable` with `statusCode` 503 |
| `deadline_exceeded`, `gateway_timeout` | `ServiceUnavailable` with `statusCode` 504 |
| `authentication` | `InvalidApiKey` |
| `permission_denied` | `PermissionDenied` |
| `invalid_request` | `InvalidRequest` with `developerMessage` = `error.message` |
| any other value, or absent | as "Kotlin unrecognized stream errors" of kotlin-chat-client defines, with `error.code` as the error code |

#### Scenario: Classify HTTP error responses

- **GIVEN** an engine that answers with the status, body and header listed
- **WHEN** the stream is collected
- **THEN** the collection fails with the kind listed

##### Example: error responses

| Status | Body | Header | Kind |
| ------ | ---- | ------ | ---- |
| 400 | `{"error":{"message":"Input blocked: prohibited content.","code":"prohibited_content"}}` | none | `Refused` with `detail` `prohibited_content` |
| 400 | `{"error":{"message":"The response was blocked.","code":"safety"}}` | none | `Refused` with `detail` `safety` |
| 402 | `{"error":{"message":"Your Prepay credit balance is depleted.","code":"payment_required"}}` | none | `QuotaExceeded` |
| 429 | `{"error":{"message":"You have exceeded your daily quota.","code":"quota_exceeded"}}` | `retry-after: 20` | `QuotaExceeded` |
| 429 | `{"error":{"message":"Rate limit exceeded. Please retry in 27s.","code":"too_many_requests"}}` | `retry-after: 27` | `RateLimited` with `retryAfter` 27 seconds |
| 429 | `{"error":{"message":"Rate limit exceeded.","code":"rate_limit_exceeded"}}` | none | `RateLimited` with `retryAfter` `null` |
| 400 | `{"error":{"message":"max_output_tokens greater than 1048576 is not supported.","code":"invalid_request"}}` | none | `InvalidRequest` with `developerMessage` `max_output_tokens greater than 1048576 is not supported.` |
| 404 | `{"error":{"message":"Model 'gemini-0' not found.","code":"not_found"}}` | none | `InvalidRequest` with `developerMessage` `Model 'gemini-0' not found.` |
| 409 | `{"error":{"message":"The request conflicts with another request.","code":"conflict"}}` | none | `InvalidRequest` with `developerMessage` `The request conflicts with another request.` |
| 400 | `{"error":{"code":"invalid_request"}}` | none | `InvalidRequest` with `developerMessage` `null` |
| 503 | `{"error":{"message":"This model is currently experiencing high demand.","code":"service_unavailable"}}` | `retry-after: 5` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` 5 seconds |
| 500 | `{"error":{"message":"An internal error has occurred.","code":"api_error"}}` | none | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| 400 | `[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"API_KEY_INVALID","domain":"googleapis.com"}]}}]` | none | `InvalidApiKey` |
| 400 | `{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"@type":"type.googleapis.com/google.rpc.LocalizedMessage","locale":"en-US"},{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"API_KEY_INVALID"}]}}` | none | `InvalidApiKey` |
| 401 | `[{"error":{"code":401,"message":"API key not valid. Please pass a valid API key.","status":"UNAUTHENTICATED","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"ACCESS_TOKEN_TYPE_UNSUPPORTED"}]}}]` | none | `InvalidApiKey` |
| 403 | `[{"error":{"code":403,"message":"Permission denied on the service.","status":"PERMISSION_DENIED","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"ACCESS_DENIED"}]}}]` | none | `PermissionDenied` |
| 400 | `[{"error":{"code":400,"message":"Request contains an invalid argument.","status":"INVALID_ARGUMENT"}}]` | none | `InvalidRequest` with `developerMessage` `Request contains an invalid argument.` |
| 400 | `[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT"}}]` | none | `InvalidRequest` with `developerMessage` `API key not valid. Please pass a valid API key.` |
| 400 | `{"error":{"code":400,"message":"User location is not supported for the API use.","status":"FAILED_PRECONDITION"}}` | none | `InvalidRequest` with `developerMessage` `User location is not supported for the API use.` |
| 400 | `[{"error":{"code":400,"status":"INVALID_ARGUMENT"}}]` | none | `InvalidRequest` with `developerMessage` `null` |
| 400 | `[{"error":{"code":400,"message":5,"status":"INVALID_ARGUMENT"}}]` | none | `InvalidRequest` with `developerMessage` `null` |
| 400 | `[{"error":{"code":400,"message":5,"details":["x",{"reason":5},{"reason":"API_KEY_INVALID"}]}}]` | none | `InvalidApiKey` |
| 400 | `[{"error":{"code":"invalid_request","details":[{"reason":"API_KEY_INVALID"}]}}]` | none | `InvalidRequest` with `developerMessage` `null` |
| 400 | `{"error":{"code":400,"message":"Bad request.","details":"API_KEY_INVALID"}}` | none | `InvalidRequest` with `developerMessage` `Bad request.` |
| 400 | `[]` | none | `InvalidRequest` with `developerMessage` `null` |
| 502 | `not json` | none | `ServiceUnavailable` with `statusCode` 502 and `retryAfter` `null` |

#### Scenario: Error event in the middle of a stream

- **GIVEN** a stream that delivers the text delta `Hel`, then an `error` event with the `error` listed, and then an `interaction.completed` event with status `completed`
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`
- **AND** the collection then fails as listed

##### Example: error events

| `error` | Failure |
| ------- | ------- |
| `{"code":"safety","message":"Blocked."}` | `Refused` with `detail` `safety` |
| `{"code":"recitation","message":"Blocked."}` | `Refused` with `detail` `recitation` |
| `{"code":"rate_limit_exceeded","message":"Rate limit exceeded."}` | `RateLimited` with `retryAfter` `null` |
| `{"code":"too_many_requests","message":"Too many requests."}` | `RateLimited` with `retryAfter` `null` |
| `{"code":"quota_exceeded","message":"Daily quota exceeded."}` | `QuotaExceeded` |
| `{"code":"api_error","message":"Internal error."}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"code":"bad_gateway","message":"Bad gateway."}` | `ServiceUnavailable` with `statusCode` 502 and `retryAfter` `null` |
| `{"code":"service_unavailable","message":"High demand."}` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` `null` |
| `{"code":"gateway_timeout","message":"Deadline expired before operation could complete."}` | `ServiceUnavailable` with `statusCode` 504 and `retryAfter` `null` |
| `{"code":"deadline_exceeded","message":"Deadline exceeded."}` | `ServiceUnavailable` with `statusCode` 504 and `retryAfter` `null` |
| `{"code":"authentication","message":"API key not valid."}` | `InvalidApiKey` |
| `{"code":"permission_denied","message":"Permission denied."}` | `PermissionDenied` |
| `{"code":"invalid_request","message":"Invalid request."}` | `InvalidRequest` with `developerMessage` `Invalid request.` |
| `{"code":"new_unknown_code","message":"Something went wrong."}` | `InvalidResponse` with `reason` `Unrecognized stream error code new_unknown_code: Something went wrong.` |
| `{"code":null,"message":"Something went wrong."}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| absent | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| `{"code":500,"message":"Something went wrong."}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
