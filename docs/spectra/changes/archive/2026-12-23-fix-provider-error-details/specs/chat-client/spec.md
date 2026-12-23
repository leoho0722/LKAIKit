## ADDED Requirements

### Requirement: Credential redaction in errors

Every client SHALL replace each occurrence of its credential, the API key or access token that it was created with, by `[REDACTED]` in the text of a provider that an error carries: the provider message of an invalid-request error, the detail of a refused error, and the description of an invalid-response error. The client SHALL do so for every error that it reports, whether the error comes from an HTTP response or from the middle of a stream. The client SHALL leave out whitespace and newlines at the start and the end of the credential when it looks for the credential in the text, because an HTTP header value does not carry them; a credential that is empty, or that holds only whitespace and newlines, SHALL leave the text unchanged. The client SHALL NOT change the text of an answer.

#### Scenario: Redact the credential in the text of an error

- **GIVEN** a client with the credential listed whose provider answers with the text delta `Key test-secret-123` and then fails with the error listed
- **WHEN** an app iterates the streaming call
- **THEN** it receives text-delta `Key test-secret-123`
- **AND** the stream then fails with the reported error listed

##### Example: redacted errors

| Credential | Error of the provider | Reported error |
| ---------- | --------------------- | -------------- |
| `test-secret-123` | invalid request, message `Header test-secret-123 is malformed: test-secret-123` | invalid request, message `Header [REDACTED] is malformed: [REDACTED]` |
| `test-secret-123` | refused, detail `test-secret-123` | refused, detail `[REDACTED]` |
| `test-secret-123` | invalid response, description `Unrecognized stream error code new_code: test-secret-123` | invalid response, description `Unrecognized stream error code new_code: [REDACTED]` |
| `test-secret-123` | invalid request, message `max_tokens: too large` | invalid request, message `max_tokens: too large` |
| `test-secret-123` | invalid request without a message | invalid request without a message |
| `test-secret-123` | service unavailable, status 500, no retry delay | service unavailable, status 500, no retry delay |
| `test-secret-123` followed by a space | invalid request, message `Key test-secret-123 is malformed.` | invalid request, message `Key [REDACTED] is malformed.` |
| `test-secret-123` followed by LF | invalid request, message `Key test-secret-123 is malformed.` | invalid request, message `Key [REDACTED] is malformed.` |
| the empty string | invalid request, message `Bad request.` | invalid request, message `Bad request.` |
| one space | invalid request, message `Bad request.` | invalid request, message `Bad request.` |

#### Scenario: Every provider client redacts its own credential

- **GIVEN** a client of the provider listed, created with the credential `test-secret-123`, whose service answers as listed
- **WHEN** an app awaits the non-streaming call
- **THEN** the call fails with the expected error listed

##### Example: provider clients

| Client | Answer of the service | Expected error |
| ------ | --------------------- | -------------- |
| Anthropic | HTTP 400 with the body `{"type":"error","error":{"type":"invalid_request_error","message":"Header test-secret-123 is malformed."}}` | invalid request, message `Header [REDACTED] is malformed.` |
| OpenAI | an `error` event with the data `{"type":"error","error":{"type":"new_type","code":"new_code","message":"Key test-secret-123 was rejected."}}` | invalid response whose description contains `Key [REDACTED] was rejected.` and does not contain `test-secret-123` |
| Codex | HTTP 400 with the body `{"detail":"Token test-secret-123 is malformed."}` | invalid request, message `Token [REDACTED] is malformed.` |
| Gemini | HTTP 400 with the body `{"error":{"code":400,"message":"Key test-secret-123 is malformed.","status":"INVALID_ARGUMENT"}}` | invalid request, message `Key [REDACTED] is malformed.` |
