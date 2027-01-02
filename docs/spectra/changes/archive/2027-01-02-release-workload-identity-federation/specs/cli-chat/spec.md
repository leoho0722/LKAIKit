## MODIFIED Requirements

### Requirement: API key resolution

`lkai` SHALL use the `--apiKey` value as the API key when it is not empty. Otherwise it SHALL use the value of the environment variable listed for the selected provider when that value is not empty. For the provider `anthropic`, `lkai` SHALL also read `LKAI_ANTHROPIC_ACCESS_TOKEN`, a short-lived access token, which it SHALL send as an access token and not as an API key; the variable that holds a credential SHALL decide its kind, never the text of the credential. When `--apiKey` is not given or empty and both `LKAI_ANTHROPIC_API_KEY` and `LKAI_ANTHROPIC_ACCESS_TOKEN` are not empty, the input SHALL be rejected with a message that names both variables, because `lkai` cannot know which one is meant. The other providers SHALL NOT read `LKAI_ANTHROPIC_ACCESS_TOKEN`. When no credential is available, the input SHALL be rejected with a message that names `--apiKey` and every environment variable that `lkai` reads for the selected provider. The help of `lkai` SHALL list the environment variables of every provider in both output languages. The text that `lkai` writes itself, namely the help, the messages of the input validation failures, the warnings, and the `Error: ` and `Details: ` lines it writes for service failures and answer write failures, SHALL NOT contain the API key or the access token. The error messages that swift-argument-parser generates repeat an argument it cannot parse as given, so a key passed as a stray argument appears in that message. The answer text SHALL be written as received, without redaction, so an answer that repeats a key contained in the prompt reaches stdout unchanged.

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
- **AND** it contains `LKAI_ANTHROPIC_ACCESS_TOKEN`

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

#### Scenario: Choose the Anthropic credential

- **GIVEN** the provider `anthropic`
- **WHEN** `lkai` resolves the credential from the inputs listed
- **THEN** the credential and the request header that carries it are the ones listed

##### Example: credential sources for anthropic

| `--apiKey` | `LKAI_ANTHROPIC_API_KEY` | `LKAI_ANTHROPIC_ACCESS_TOKEN` | Credential | Request header |
| ---------- | ------------------------ | ----------------------------- | ---------- | -------------- |
| not given | `sk-env` | not set | `sk-env` | `x-api-key` |
| not given | not set | `token-env` | `token-env` | `Authorization: Bearer` |
| not given | empty string | `token-env` | `token-env` | `Authorization: Bearer` |
| not given | `sk-env` | empty string | `sk-env` | `x-api-key` |
| `sk-flag` | `sk-env` | `token-env` | `sk-flag` | `x-api-key` |
| not given | `sk-env` | `token-env` | rejected, message names both variables | none |
| empty string | `sk-env` | `token-env` | rejected, message names both variables | none |
| not given | not set | not set | rejected, message names `--apiKey` and both variables | none |

#### Scenario: Another provider ignores the Anthropic access token

- **GIVEN** `LKAI_ANTHROPIC_ACCESS_TOKEN` is set and `LKAI_OPENAI_API_KEY` is not set
- **WHEN** `lkai` runs with `--provider openai` and without `--apiKey`
- **THEN** the input is rejected with a message that names `--apiKey` and `LKAI_OPENAI_API_KEY`

### Requirement: Input validation failures

When at least one chat option is given and the input is invalid, `lkai` SHALL check the rules below in the listed order and report only the first rule that fails. It SHALL print to stderr a first line that starts with `Error: ` and names the option, file path or environment variable listed for that rule, followed by the usage information; SHALL print nothing to stdout; SHALL NOT send any chat request; and SHALL exit with status 64. Values that swift-argument-parser itself rejects, such as an unknown `--provider` value or a non-integer `--max-output-tokens`, SHALL also exit with status 64.

#### Scenario: Report the first failing rule

- **GIVEN** the `lkai` executable built on macOS 26 or later and, unless the rule says otherwise, no credential environment variable set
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
| 11 | both Anthropic credential variables are set | `--provider anthropic -m x -p hi` with `LKAI_ANTHROPIC_API_KEY` and `LKAI_ANTHROPIC_ACCESS_TOKEN` set | `LKAI_ANTHROPIC_ACCESS_TOKEN` |

#### Scenario: Reject a value the parser does not accept

- **GIVEN** the `lkai` executable built on macOS 26 or later
- **WHEN** `lkai --provider bogus -m x -p hi` runs
- **THEN** stderr's first line starts with `Error: ` and contains `bogus`
- **AND** stdout is empty
- **AND** the process exits with status 64
