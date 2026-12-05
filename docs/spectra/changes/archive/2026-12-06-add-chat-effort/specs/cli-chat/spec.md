## ADDED Requirements

### Requirement: Effort option

`lkai` SHALL accept the option `--effort <effort>`, whose value is one of `none`, `minimal`, `low`, `medium`, `high`, `xhigh` and `max`, the raw values of the effort levels that the chat-client capability defines. When the option is given, the chat request SHALL carry the effort level whose raw value is the option's value; when it is not given, the chat request SHALL carry no effort level. A value outside that list SHALL be rejected by swift-argument-parser as the "Input validation failures" requirement describes for values the parser does not accept: stderr's first line starts with `Error: ` and contains the value, stdout is empty, no chat request is sent, and the process exits with status 64. The help text SHALL list the option with its seven values. The option alone SHALL NOT start a chat, as the "Help when no chat option is given" requirement defines.

#### Scenario: Set the effort level from the option

- **GIVEN** the API key `sk-test` is given with `--apiKey`
- **WHEN** `lkai --provider codex -m gpt-6-luna -p "Reply with OK." --effort <value>` runs with a listed value
- **THEN** the request sent through the provider's client carries the listed effort level

##### Example: effort values

| `--effort` value | Effort level |
| ---------------- | ------------ |
| `none` | `noReasoning` |
| `minimal` | `minimal` |
| `low` | `low` |
| `medium` | `medium` |
| `high` | `high` |
| `xhigh` | `xhigh` |
| `max` | `max` |

#### Scenario: Leave the effort level absent without the option

- **GIVEN** the API key `sk-test` is given with `--apiKey`
- **WHEN** `lkai --provider anthropic -m claude-opus-5-5 -p "Reply with OK."` runs
- **THEN** the request sent through the provider's client has no effort level

#### Scenario: Reject an unknown effort value

- **GIVEN** the `lkai` executable built on macOS 26 or later
- **WHEN** `lkai --provider openai -m x -p hi --apiKey sk-test --effort bogus` runs
- **THEN** stderr's first line starts with `Error: ` and contains `bogus`
- **AND** stdout is empty
- **AND** no chat request is sent
- **AND** the process exits with status 64

#### Scenario: List the effort values in the help

- **GIVEN** the `lkai` executable built on macOS 26 or later
- **WHEN** `lkai --help` runs
- **THEN** stdout lists the `--effort` option
- **AND** stdout contains each of `none`, `minimal`, `low`, `medium`, `high`, `xhigh` and `max` as the option's values
- **AND** the process exits with status 0

## MODIFIED Requirements

### Requirement: Chat request construction

When the input passes validation, `lkai` SHALL send exactly one chat request through the client of the selected provider, created with that client's default settings and an ephemeral `URLSession` configured as described in "Network timeout". The request SHALL use the `--model` value unchanged as the model, SHALL contain exactly one message whose role is user and whose text is the prompt text unchanged, SHALL have no system prompt, SHALL use the `--max-output-tokens` value as the maximum output tokens, which is 4096 when the option is not given, and SHALL carry the effort level that the "Effort option" requirement defines, which is none when `--effort` is not given.

#### Scenario: Map the provider to its client

- **GIVEN** valid input with a prompt and an API key
- **WHEN** `lkai` runs with `--provider <provider>`
- **THEN** the request is sent through the client listed for that provider

##### Example: provider values

| `--provider` value | Client | Client description |
| ------------------ | ------ | ------------------ |
| `anthropic` | `LKAnthropicClient` | `LKAnthropicClient(refusalFallback: disabled)` |
| `openai` | `LKOpenAIClient` | `LKOpenAIClient(shouldStoreResponses: false)` |
| `google` | `LKGeminiClient` | `LKGeminiClient(shouldStoreResponses: false)` |
| `codex` | `LKOpenAICodexClient` | `LKOpenAICodexClient()` |

#### Scenario: Build the request from the options

- **GIVEN** the API key `sk-test` is given with `--apiKey`
- **WHEN** `lkai --provider anthropic -m claude-opus-5-5 -p "Reply with OK."` runs
- **THEN** the request's model is `claude-opus-5-5`
- **AND** the request's messages are exactly one user message with the text `Reply with OK.`
- **AND** the request's system prompt is nil
- **AND** the request's maximum output tokens is 4096
- **AND** the request has no effort level

#### Scenario: Send the prompt file content unchanged

- **GIVEN** a UTF-8 file `prompt.md` whose content is `# Title` followed by an LF and `Body` followed by an LF
- **WHEN** `lkai --provider openai -m gpt-6-luna -f prompt.md --apiKey sk-test` runs
- **THEN** the text of the request's only message is the file content, including the trailing LF
