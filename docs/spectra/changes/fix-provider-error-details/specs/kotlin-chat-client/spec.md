## ADDED Requirements

### Requirement: Kotlin credential redaction in errors

Every client of this library SHALL replace each occurrence of its API key by `[REDACTED]` in the `developerMessage` of `LKAIException.InvalidRequest`, the `detail` of `LKAIException.Refused` and the `reason` of `LKAIException.InvalidResponse` before a collection fails with the exception, whether the text comes from an HTTP response or from the middle of a stream. An API key that is empty, or that holds only whitespace, SHALL leave the text unchanged. The client SHALL NOT change the text of an answer.

#### Scenario: Redact the API key in the text of an error

- **GIVEN** a client with the API key listed whose service answers with the text delta `Key test-secret-123` and then fails with the error listed
- **WHEN** the stream is collected
- **THEN** the collector receives `TextDelta("Key test-secret-123")`
- **AND** the collection then fails with the reported error listed

##### Example: redacted errors

| API key | Error of the service | Reported error |
| ------- | -------------------- | -------------- |
| `test-secret-123` | `InvalidRequest` with `developerMessage` `Header test-secret-123 is malformed: test-secret-123` | `InvalidRequest` with `developerMessage` `Header [REDACTED] is malformed: [REDACTED]` |
| `test-secret-123` | `Refused` with `detail` `test-secret-123` | `Refused` with `detail` `[REDACTED]` |
| `test-secret-123` | `InvalidResponse` with `reason` `Unrecognized stream error code new_code: test-secret-123` | `InvalidResponse` with `reason` `Unrecognized stream error code new_code: [REDACTED]` |
| `test-secret-123` | `InvalidRequest` with `developerMessage` `max_tokens: too large` | `InvalidRequest` with `developerMessage` `max_tokens: too large` |
| `test-secret-123` | `InvalidRequest` with `developerMessage` `null` | `InvalidRequest` with `developerMessage` `null` |
| `test-secret-123` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` | `ServiceUnavailable` with `statusCode` 500 and `retryAfter` `null` |
| the empty string | `InvalidRequest` with `developerMessage` `Bad request.` | `InvalidRequest` with `developerMessage` `Bad request.` |

#### Scenario: Keep the error of the request check when the API key is blank

- **GIVEN** a client created with an API key that is one space
- **WHEN** the app collects the stream of a request without messages
- **THEN** the collection fails with `InvalidRequest` whose `developerMessage` is `messages must not be empty`

#### Scenario: Every provider client redacts its own API key

- **GIVEN** a client of the provider listed, created with the API key `test-secret-123`, whose service answers as listed
- **WHEN** the stream is collected
- **THEN** the collection fails with the expected error listed

##### Example: provider clients

| Client | Answer of the service | Expected error |
| ------ | --------------------- | -------------- |
| `LKAnthropicClient` | HTTP 400 with the body `{"type":"error","error":{"type":"invalid_request_error","message":"Header test-secret-123 is malformed."}}` | `InvalidRequest` with `developerMessage` `Header [REDACTED] is malformed.` |
| `LKOpenAIClient` | an `error` event with the data `{"type":"error","error":{"type":"new_type","code":"new_code","message":"Key test-secret-123 was rejected."}}` | `InvalidResponse` with `reason` `Unrecognized stream error code new_code: Key [REDACTED] was rejected.` |
| `LKGeminiClient` | HTTP 400 with the body `{"error":{"code":400,"message":"Key test-secret-123 is malformed.","status":"INVALID_ARGUMENT"}}` | `InvalidRequest` with `developerMessage` `Key [REDACTED] is malformed.` |
