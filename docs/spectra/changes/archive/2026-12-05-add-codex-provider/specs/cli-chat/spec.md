## MODIFIED Requirements

### Requirement: Chat request construction

When the input passes validation, `lkai` SHALL send exactly one chat request through the client of the selected provider, created with that client's default settings and an ephemeral `URLSession` configured as described in "Network timeout". The request SHALL use the `--model` value unchanged as the model, SHALL contain exactly one message whose role is user and whose text is the prompt text unchanged, SHALL have no system prompt, and SHALL use the `--max-output-tokens` value as the maximum output tokens, which is 4096 when the option is not given.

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

#### Scenario: Send the prompt file content unchanged

- **GIVEN** a UTF-8 file `prompt.md` whose content is `# Title` followed by an LF and `Body` followed by an LF
- **WHEN** `lkai --provider openai -m gpt-6-luna -f prompt.md --apiKey sk-test` runs
- **THEN** the text of the request's only message is the file content, including the trailing LF

### Requirement: API key resolution

`lkai` SHALL use the `--apiKey` value as the API key when it is not empty. Otherwise it SHALL use the value of the environment variable listed for the selected provider when that value is not empty. For the provider `codex`, the API key is the ChatGPT access token found as `tokens.access_token` in the `auth.json` of the Codex CLI. When neither is available, the input SHALL be rejected with a message that names both `--apiKey` and that environment variable. The help of `lkai` SHALL list the environment variable of every provider in both output languages, and SHALL state in both output languages that the value for `codex` is `tokens.access_token`. The text that `lkai` writes itself, namely the help, the messages of the input validation failures, the warnings, and the `Error: ` and `Details: ` lines it writes for service failures and answer write failures, SHALL NOT contain the API key. The error messages that swift-argument-parser generates repeat an argument it cannot parse as given, so a key passed as a stray argument appears in that message. The answer text SHALL be written as received, without redaction, so an answer that repeats a key contained in the prompt reaches stdout unchanged.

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
- **AND** `LKAI_ANTHROPIC_API_KEY`, `LKAI_OPENAI_API_KEY`, `LKAI_GEMINI_API_KEY` and `LKAI_CODEX_ACCESS_TOKEN` are all set, each to a different value
- **WHEN** `lkai` runs with `--provider <provider>`
- **THEN** the API key is the value of the environment variable listed for that provider

##### Example: environment variables

| `--provider` value | Environment variable |
| ------------------ | -------------------- |
| `anthropic` | `LKAI_ANTHROPIC_API_KEY` |
| `openai` | `LKAI_OPENAI_API_KEY` |
| `google` | `LKAI_GEMINI_API_KEY` |
| `codex` | `LKAI_CODEX_ACCESS_TOKEN` |

#### Scenario: List every environment variable in the help

- **GIVEN** the output language `en-US` or `zh-TW`
- **WHEN** the help of `lkai` is generated
- **THEN** it contains the environment variable of every `--provider` value listed in "environment variables"

#### Scenario: Describe the Codex value in the help

- **GIVEN** the output language `en-US` or `zh-TW`
- **WHEN** the help of `lkai` is generated
- **THEN** it contains `tokens.access_token`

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
| 11 | the Codex access token has expired | `--provider codex -m x -p hi --apiKey eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln` | `LKAI_CODEX_ACCESS_TOKEN` |

#### Scenario: Reject a value the parser does not accept

- **GIVEN** the `lkai` executable built on macOS 26 or later
- **WHEN** `lkai --provider bogus -m x -p hi` runs
- **THEN** stderr's first line starts with `Error: ` and contains `bogus`
- **AND** stdout is empty
- **AND** the process exits with status 64

## ADDED Requirements

### Requirement: Codex access token expiry check

For the provider `codex`, `lkai` SHALL read the resolved API key as an access token, as the codex-provider capability's "Access token claims" requirement defines, and SHALL report rule 11 of "Input validation failures" when the token has an expiration that is not later than the current time. The message SHALL contain the expiration as an ISO 8601 UTC date and time without fractional seconds, such as `1970-01-01T00:00:01Z`, the environment variable `LKAI_CODEX_ACCESS_TOKEN`, and `tokens.access_token`, in both output languages, and SHALL NOT contain the token. When the token has no expiration, `lkai` SHALL send the request and leave the decision to the service. For every other provider, `lkai` SHALL NOT check the API key for an expiration. `lkai` SHALL NOT read any file of the Codex CLI and SHALL NOT refresh the access token.

#### Scenario: Check the expiration of the Codex access token

- **GIVEN** valid input with the model `gpt-6-luna` and the prompt `hi`
- **WHEN** `lkai` runs with the `--provider` value and the `--apiKey` value listed
- **THEN** the outcome is the one listed

##### Example: access token expiry

| `--provider` | `--apiKey` | Outcome |
| ------------ | ---------- | ------- |
| `codex` | `eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln` (expires 1970-01-01T00:00:01Z) | no request is sent; stderr's first line starts with `Error: ` and contains `1970-01-01T00:00:01Z`, `LKAI_CODEX_ACCESS_TOKEN` and `tokens.access_token`; stderr does not contain the token; exit status 64 |
| `codex` | `eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln` (expires 2100-01-01T00:00:00Z) | the request is sent through `LKOpenAICodexClient` |
| `codex` | `codex-test-token` (no expiration) | the request is sent through `LKOpenAICodexClient` |
| `openai` | `eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln` | the request is sent through `LKOpenAIClient` |
