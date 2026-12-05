## MODIFIED Requirements

### Requirement: Chat request content

A chat request SHALL contain a model identifier, an ordered list of messages whose role is either user or assistant and whose content is text, an optional system prompt, a maximum number of output tokens, and an optional effort level. The effort level SHALL be one of the levels `none`, `minimal`, `low`, `medium`, `high`, `xhigh` and `max`, listed from the lowest to the highest, which `LKAIEffort` exposes as one case each with the level as its raw value; the case for `none` SHALL be named `noReasoning`, so that writing `.none` for an optional effort level cannot be read as a level. A request created without an effort level SHALL have none, and a chat client SHALL then send no effort setting, so the provider's default applies. A chat client SHALL reject a request whose model identifier is empty, whose message list is empty, or whose maximum number of output tokens is less than 1, by failing with an invalid-request error before it sends any network request. A chat client SHALL NOT reject a request because of its effort level: whether a provider and a model accept a level is left to the provider's service. This rule applies to both the streaming call and the non-streaming call.

#### Scenario: Reject an invalid request before sending

- **GIVEN** a chat client whose network requests are recorded
- **WHEN** the client is called through the streaming call or the non-streaming call with a request that breaks one of the rules above
- **THEN** the call fails with an invalid-request error
- **AND** no network request is recorded

##### Example: invalid requests

| Model | Messages | Maximum output tokens | Expected |
| ----- | -------- | --------------------- | -------- |
| `""` | user "Hi" | 1024 | invalid-request error |
| `claude-opus-5-5` | none | 1024 | invalid-request error |
| `claude-opus-5-5` | user "Hi" | 0 | invalid-request error |

#### Scenario: Create a request without an effort level

- **GIVEN** the model `claude-opus-5-5`, one user message "Hi" and the maximum output tokens 1024
- **WHEN** a chat request is created from them without an effort level
- **THEN** the request has no effort level

#### Scenario: Accept every effort level in an otherwise valid request

- **GIVEN** a request with the model `claude-opus-5-5`, one user message "Hi" and the maximum output tokens 1024
- **WHEN** the request carries an effort level and is checked against the rules above
- **THEN** the check passes for every effort level

#### Scenario: List the effort levels

- **GIVEN** the `LKAIEffort` type
- **WHEN** its cases are listed in declaration order
- **THEN** each case has the name and the raw value listed below, in this order

##### Example: effort levels

| Case | Raw value |
| ---- | --------- |
| `noReasoning` | `none` |
| `minimal` | `minimal` |
| `low` | `low` |
| `medium` | `medium` |
| `high` | `high` |
| `xhigh` | `xhigh` |
| `max` | `max` |
