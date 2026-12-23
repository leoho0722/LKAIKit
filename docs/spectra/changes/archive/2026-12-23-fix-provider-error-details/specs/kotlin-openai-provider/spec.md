## MODIFIED Requirements

### Requirement: Kotlin OpenAI error mapping

In this requirement, the policy codes are `cyber_policy`, `bio_policy` and `misalignment_policy_violation`, and the quota codes are `insufficient_quota`, `billing_hard_limit_reached`, `credit_balance_exhausted`, `organization_spend_limit_exceeded`, `project_spend_limit_exceeded`, `organization_usage_limit_exceeded` and `api_key_spend_limit_exceeded`.

For a response whose status code is outside 200 to 299, `LKOpenAIClient` SHALL classify the body that "Kotlin HTTP exchange" of kotlin-chat-client reads by the first rule that matches:

1. A body that is not a JSON object with an `error` object whose `message`, `type` and `code` are each a string, `null` or omitted follows the default HTTP status classification of kotlin-chat-client.
2. A policy code in `error.code` is `Refused` whose `detail` is the code.
3. A quota code in `error.code`, or `error.type` equal to `insufficient_quota`, is `QuotaExceeded`.
4. A status code that the default HTTP status classification reports as `InvalidRequest` is `InvalidRequest` whose `developerMessage` is `error.message`.
5. Every other response follows the default HTTP status classification.

The data of an `error` event has one of two formats: an `error` object that holds `type`, `code` and `message`, or, when `error` is `null` or omitted, `code` and `message` at the top level. The API reference documents only the second format, but the API also sends the first. When `error` is an object, the client SHALL NOT read `code` and `message` at the top level. The error of an `error` event and the `response.error` of a `response.failed` event SHALL be classified by `code` as listed, with no retry delay, with two exceptions for an `error` object of an `error` event and for a `response.error`: one whose `type` is `insufficient_quota` and whose `code` is not a policy code SHALL be `QuotaExceeded`, and one whose `type` is `invalid_request_error` and whose `code` is `null` or omitted SHALL be `InvalidRequest` whose `developerMessage` is the `message`. A `response.failed` event without `response.error` SHALL be classified as an error without a code. An event is malformed as "Kotlin OpenAI stream parsing" defines when its `code` or `message` is present and is neither a string nor `null`, or when it is an `error` event whose `error` is present and is neither an object nor `null`, or whose `error.type` is present and is neither a string nor `null`. The client SHALL ignore a `type` of `response.error` that is not a string. The client SHALL NOT read the top-level `type` of an `error` event as the type of the error, because it names the event.

| `code` | Kind |
| ------ | ---- |
| a policy code | `Refused` with `detail` = the code |
| a quota code | `QuotaExceeded` |
| `rate_limit_exceeded`, `slow_down` | `RateLimited` |
| `server_is_overloaded` | `ServiceUnavailable` with `statusCode` 503 |
| `server_error`, `vector_store_timeout` | `ServiceUnavailable` with `statusCode` 500 |
| `invalid_prompt`, `data_residency_mismatch`, `context_length_exceeded` | `InvalidRequest` with `developerMessage` = `message` |
| any other value, or absent | as "Kotlin unrecognized stream errors" of kotlin-chat-client defines, with `code` as the error code |

#### Scenario: Classify HTTP error responses

- **GIVEN** an engine that answers with the status, body and header listed
- **WHEN** the stream is collected
- **THEN** the collection fails with the kind listed

##### Example: error responses

| Status | `error` object, or the whole body where the row says so | Header | Kind |
| ------ | ------------------------------------------------------- | ------ | ---- |
| 401 | `{"message":"Incorrect API key provided.","type":"invalid_request_error","code":"invalid_api_key"}` | none | `InvalidApiKey` |
| 402 | `{"message":"Payment required.","type":"invalid_request_error","code":null}` | none | `QuotaExceeded` |
| 403 | `{"message":"Country, region, or territory not supported","type":"request_forbidden","code":"unsupported_country_region_territory"}` | none | `PermissionDenied` |
| 403 | `{"message":"This request was stopped by misalignment monitoring.","type":"invalid_request_error","code":"misalignment_policy_violation"}` | none | `Refused` with `detail` `misalignment_policy_violation` |
| 400 | `{"message":"This request was flagged as potentially suspicious.","type":"invalid_request_error","code":"cyber_policy"}` | none | `Refused` with `detail` `cyber_policy` |
| 429 | `{"message":"Rate limit reached for requests","type":"requests","code":"rate_limit_exceeded"}` | `retry-after: 20` | `RateLimited` with `retryAfter` 20 seconds |
| 429 | `{"message":"Please slow down.","type":"rate_limit_error","code":"slow_down"}` | none | `RateLimited` with `retryAfter` `null` |
| 429 | `{"message":"You exceeded your current quota.","type":"insufficient_quota","code":"insufficient_quota"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Your credit balance is exhausted.","type":"requests","code":"credit_balance_exhausted"}` | `retry-after: 20` | `QuotaExceeded` |
| 429 | `{"message":"Organization spend limit exceeded.","type":"requests","code":"organization_spend_limit_exceeded"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Project spend limit exceeded.","type":"requests","code":"project_spend_limit_exceeded"}` | none | `QuotaExceeded` |
| 429 | `{"message":"API key spend limit exceeded.","type":"requests","code":"api_key_spend_limit_exceeded"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Organization usage limit exceeded.","type":"requests","code":"organization_usage_limit_exceeded"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Billing hard limit reached.","type":"requests","code":"billing_hard_limit_reached"}` | none | `QuotaExceeded` |
| 429 | `{"message":"Quota exhausted.","type":"insufficient_quota","code":null}` | none | `QuotaExceeded` |
| 429 | `{"type":"insufficient_quota","code":"insufficient_quota"}` | none | `QuotaExceeded` |
| 400 | `{"message":"Your input exceeds the context window of this model.","type":"invalid_request_error","code":null}` | none | `InvalidRequest` with `developerMessage` `Your input exceeds the context window of this model.` |
| 404 | `{"message":"The model 'gpt-0' does not exist.","type":"invalid_request_error","code":"model_not_found"}` | none | `InvalidRequest` with `developerMessage` `The model 'gpt-0' does not exist.` |
| 422 | `{"message":"Unprocessable input.","type":"invalid_request_error","code":null}` | none | `InvalidRequest` with `developerMessage` `Unprocessable input.` |
| 400 | `{}` | none | `InvalidRequest` with `developerMessage` `null` |
| 400 | `{"message":"Bad request","type":"invalid_request_error","code":400}` | none | `InvalidRequest` with `developerMessage` `null` |
| 503 | `{"message":"Model temporarily overloaded","type":"service_unavailable_error","code":"server_is_overloaded"}` | `retry-after: 5` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` 5 seconds |
| 500 | `{"message":"The server had an error while processing your request.","type":"server_error","code":null}` | none | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| 502 | the whole body is `not json` | none | `ServiceUnavailable` with `statusCode` 502 and `retryAfter` `null` |

#### Scenario: Error event in the middle of a stream

- **GIVEN** a stream that delivers the text delta `Hel`, then an `error` event with the `code` and `message` listed, and then a `response.completed` event
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`
- **AND** the collection then fails as listed

##### Example: error events

| `code` | `message` | Failure |
| ------ | --------- | ------- |
| `rate_limit_exceeded` | `Rate limit reached.` | `RateLimited` with `retryAfter` `null` |
| `slow_down` | `Please slow down.` | `RateLimited` with `retryAfter` `null` |
| `insufficient_quota` | `You exceeded your current quota.` | `QuotaExceeded` |
| `api_key_spend_limit_exceeded` | `API key spend limit exceeded.` | `QuotaExceeded` |
| `server_is_overloaded` | `Model temporarily overloaded` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` `null` |
| `server_error` | `The model failed to generate a response.` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `vector_store_timeout` | `Vector store timed out.` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `cyber_policy` | `Request flagged.` | `Refused` with `detail` `cyber_policy` |
| `bio_policy` | `Request blocked.` | `Refused` with `detail` `bio_policy` |
| `misalignment_policy_violation` | `Request stopped.` | `Refused` with `detail` `misalignment_policy_violation` |
| `invalid_prompt` | `Invalid prompt.` | `InvalidRequest` with `developerMessage` `Invalid prompt.` |
| `data_residency_mismatch` | `Data residency mismatch.` | `InvalidRequest` with `developerMessage` `Data residency mismatch.` |
| `new_unknown_code` | `Something went wrong.` | `InvalidResponse` with `reason` `Unrecognized stream error code new_unknown_code: Something went wrong.` |
| `null` | `Something went wrong.` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| absent | absent | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| the number `500` | `Something went wrong.` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |

#### Scenario: Error event with a nested error object

- **GIVEN** a stream that delivers the text delta `Hel` and then an event with the data listed
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`
- **AND** the collection then fails as listed

##### Example: nested error events

| Event data | Failure |
| ---------- | ------- |
| `{"type":"error","error":{"type":"insufficient_quota","code":"credit_balance_exhausted","message":"You have no credits remaining.","param":null}}` | `QuotaExceeded` |
| `{"type":"error","error":{"type":"insufficient_quota","code":null,"message":"You exceeded your current quota."}}` | `QuotaExceeded` |
| `{"type":"error","error":{"type":"invalid_request_error","code":"cyber_policy","message":"Request flagged."}}` | `Refused` with `detail` `cyber_policy` |
| `{"type":"error","error":{"type":"insufficient_quota","code":"bio_policy","message":"Request blocked."}}` | `Refused` with `detail` `bio_policy` |
| `{"type":"error","error":{"type":"server_error","code":null,"message":"Sorry, something went wrong.","param":null}}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"type":"error","error":{"type":"new_type","code":"new_unknown_code","message":"Something went wrong."}}` | `InvalidResponse` with `reason` `Unrecognized stream error code new_unknown_code: Something went wrong.` |
| `{"type":"error","error":{"type":"invalid_request_error","code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}}` | `InvalidRequest` with `developerMessage` `Your input exceeds the context window of this model.` |
| `{"type":"error","error":{"type":"invalid_request_error","code":null,"message":"Your input exceeds the context window of this model."}}` | `InvalidRequest` with `developerMessage` `Your input exceeds the context window of this model.` |
| `{"type":"error","error":{"type":"invalid_request_error","code":"new_unknown_code","message":"Something went wrong."}}` | `InvalidResponse` with `reason` `Unrecognized stream error code new_unknown_code: Something went wrong.` |
| `{"type":"error","error":{}}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"type":"error","code":5,"message":5,"error":{"code":"server_is_overloaded"}}` | `ServiceUnavailable` with `statusCode` 503 and `retryAfter` `null` |
| `{"type":"error","error":null,"code":"insufficient_quota","message":"You exceeded your current quota."}` | `QuotaExceeded` |
| `{"type":"error","error":"server_error"}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| `{"type":"error","error":{"type":5,"code":"server_error"}}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |
| `{"type":"error","error":{"type":"server_error","code":500}}` | `InvalidResponse` whose `reason` starts with `Malformed stream event` |

#### Scenario: Failed response in the middle of a stream

- **GIVEN** a stream that delivers the text delta `Hel` and then a `response.failed` event with the `response.error` listed
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Hel")`
- **AND** the collection then fails as listed

##### Example: failed responses

| `response.error` | Failure |
| ---------------- | ------- |
| `{"code":"rate_limit_exceeded","message":"Rate limit reached."}` | `RateLimited` with `retryAfter` `null` |
| `{"code":"server_error","message":"The model failed to generate a response."}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"code":"bio_policy","message":"Request blocked."}` | `Refused` with `detail` `bio_policy` |
| `{"code":"invalid_prompt","message":"Invalid prompt."}` | `InvalidRequest` with `developerMessage` `Invalid prompt.` |
| `{"code":"context_length_exceeded","message":"Your input exceeds the context window of this model."}` | `InvalidRequest` with `developerMessage` `Your input exceeds the context window of this model.` |
| `{"type":"insufficient_quota","code":null,"message":"You exceeded your current quota."}` | `QuotaExceeded` |
| `{"type":"insufficient_quota","code":"bio_policy","message":"Request blocked."}` | `Refused` with `detail` `bio_policy` |
| `{"type":5,"code":"server_error","message":"Failed."}` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| `{"type":"invalid_request_error","message":"Invalid request."}` | `InvalidRequest` with `developerMessage` `Invalid request.` |
| `{"code":"new_unknown_code"}` | `InvalidResponse` with `reason` `Unrecognized stream error code new_unknown_code: no message` |
| absent | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
