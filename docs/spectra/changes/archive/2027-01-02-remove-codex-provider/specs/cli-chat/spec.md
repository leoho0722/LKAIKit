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

### Requirement: API key resolution

`lkai` SHALL use the `--apiKey` value as the API key when it is not empty. Otherwise it SHALL use the value of the environment variable listed for the selected provider when that value is not empty. When neither is available, the input SHALL be rejected with a message that names both `--apiKey` and that environment variable. The help of `lkai` SHALL list the environment variable of every provider in both output languages. The text that `lkai` writes itself, namely the help, the messages of the input validation failures, the warnings, and the `Error: ` and `Details: ` lines it writes for service failures and answer write failures, SHALL NOT contain the API key. The error messages that swift-argument-parser generates repeat an argument it cannot parse as given, so a key passed as a stray argument appears in that message. The answer text SHALL be written as received, without redaction, so an answer that repeats a key contained in the prompt reaches stdout unchanged.

#### Scenario: Choose the API key source

- **GIVEN** the provider `openai`
- **WHEN** `lkai` resolves the API key from the inputs listed
- **THEN** the resolved key is the one listed

##### Example: key sources for openai

| `--apiKey` | `LKAI_OPENAI_API_KEY` | Resolved key |
| ---------- | --------------------- | ------------ |
| `sk-flag` | `sk-env` | `sk-flag` |
| not given | `sk-env` | `sk-env` |
| empty string | `sk-env` | `sk-env` |
| not given | not set | rejected, message names `--apiKey` and `LKAI_OPENAI_API_KEY` |
| not given | empty string | rejected, message names `--apiKey` and `LKAI_OPENAI_API_KEY` |

#### Scenario: Read the environment variable of the selected provider

- **GIVEN** `--apiKey` is not given
- **AND** `LKAI_ANTHROPIC_API_KEY`, `LKAI_OPENAI_API_KEY` and `LKAI_GEMINI_API_KEY` are all set, each to a different value
- **WHEN** `lkai` runs with `--provider <provider>`
- **THEN** the API key is the value of the environment variable listed for that provider

##### Example: environment variables

| `--provider` value | Environment variable |
| ------------------ | -------------------- |
| `anthropic` | `LKAI_ANTHROPIC_API_KEY` |
| `openai` | `LKAI_OPENAI_API_KEY` |
| `google` | `LKAI_GEMINI_API_KEY` |

#### Scenario: List every environment variable in the help

- **GIVEN** the output language `en-US` or `zh-TW`
- **WHEN** the help of `lkai` is generated
- **THEN** it contains the environment variable of every `--provider` value listed in "environment variables"

#### Scenario: Keep the key out of error output

- **GIVEN** the API key `sk-secret-123` is given with `--apiKey`
- **WHEN** `lkai --provider openai -m gpt-6-luna -p hi --apiKey sk-secret-123 --max-output-tokens 0` runs
- **THEN** stderr's first line starts with `Error: ` and contains `--max-output-tokens`
- **AND** neither stdout nor stderr contains `sk-secret-123`
- **AND** the process exits with status 64

#### Scenario: Write an answer that repeats the key unchanged

- **GIVEN** the API key in use is `sk-secret-123`
- **AND** the chat call completes with the finish reason `completed` and the text `key: sk-secret-123`
- **WHEN** `lkai` runs without `--stream`
- **THEN** stdout is exactly `key: sk-secret-123` followed by an LF
- **AND** stderr is empty

### Requirement: Input validation failures

When at least one chat option is given and the input is invalid, `lkai` SHALL check the rules below in the listed order and report only the first rule that fails. It SHALL print to stderr a first line that starts with `Error: ` and names the option, file path or environment variable listed for that rule, followed by the usage information; SHALL print nothing to stdout; SHALL NOT send any chat request; and SHALL exit with status 64. Values that swift-argument-parser itself rejects, such as an unknown `--provider` value or a non-integer `--max-output-tokens`, SHALL also exit with status 64.

#### Scenario: Report the first failing rule

- **GIVEN** the `lkai` executable built on macOS 26 or later and none of the environment variables listed in "environment variables" set
- **WHEN** `lkai` runs with input that breaks a rule listed below
- **THEN** stderr's first line starts with `Error: ` and contains the named token
- **AND** stdout is empty
- **AND** the process exits with status 64

##### Example: validation rules in order

| Order | Rule broken | Example input | Named token |
| ----- | ----------- | ------------- | ----------- |
| 1 | `--provider` is missing | `-m x -p hi` | `--provider` |
| 2 | `--model` is missing or empty | `--provider openai -p hi` | `--model` |
| 3 | both prompt options are given | `--provider openai -m x -p hi -f a.txt` | `--prompt-file` |
| 4 | neither prompt option is given | `--provider openai -m x` | `--prompt` |
| 5 | the prompt file extension is not `txt` or `md` | `--provider openai -m x -f a.json` | `--prompt-file` |
| 6 | the prompt file cannot be read as UTF-8 | `--provider openai -m x -f missing.txt` | `missing.txt` |
| 7 | the prompt is blank | `--provider openai -m x -p " "` | `--prompt` |
| 8 | `--max-output-tokens` is less than 1 | `--provider openai -m x -p hi --max-output-tokens 0` | `--max-output-tokens` |
| 9 | `--timeout` is less than 1 | `--provider openai -m x -p hi --timeout 0` | `--timeout` |
| 10 | no API key is available | `--provider openai -m x -p hi` | `LKAI_OPENAI_API_KEY` |

#### Scenario: Reject a value the parser does not accept

- **GIVEN** the `lkai` executable built on macOS 26 or later
- **WHEN** `lkai --provider bogus -m x -p hi` runs
- **THEN** stderr's first line starts with `Error: ` and contains `bogus`
- **AND** stdout is empty
- **AND** the process exits with status 64

### Requirement: Effort option

`lkai` SHALL accept the option `--effort <effort>`, whose value is one of `none`, `minimal`, `low`, `medium`, `high`, `xhigh` and `max`, the raw values of the effort levels that the chat-client capability defines. When the option is given, the chat request SHALL carry the effort level whose raw value is the option's value; when it is not given, the chat request SHALL carry no effort level. A value outside that list SHALL be rejected by swift-argument-parser as the "Input validation failures" requirement describes for values the parser does not accept: stderr's first line starts with `Error: ` and contains the value, stdout is empty, no chat request is sent, and the process exits with status 64. The help text SHALL list the option with its seven values. The option alone SHALL NOT start a chat, as the "Help when no chat option is given" requirement defines.

#### Scenario: Set the effort level from the option

- **GIVEN** the API key `sk-test` is given with `--apiKey`
- **WHEN** `lkai --provider openai -m gpt-6-luna -p "Reply with OK." --effort <value>` runs with a listed value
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

## REMOVED Requirements

### Requirement: Codex access token expiry check

**Reason**: `lkai` no longer accepts the provider `codex`, so this behavior applies to no provider.

**Migration**: Use `lkai` with `--provider anthropic`, `openai` or `google` and the API key of that provider.

### Requirement: Missing Codex access token message

**Reason**: `lkai` no longer accepts the provider `codex`, so this behavior applies to no provider.

**Migration**: Use `lkai` with `--provider anthropic`, `openai` or `google` and the API key of that provider.
