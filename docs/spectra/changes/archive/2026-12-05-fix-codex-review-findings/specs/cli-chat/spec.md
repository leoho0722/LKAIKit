## MODIFIED Requirements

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
| 11 | the Codex access token has expired or expires within 5 minutes | `--provider codex -m x -p hi --apiKey eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln` | `LKAI_CODEX_ACCESS_TOKEN` |

#### Scenario: Reject a value the parser does not accept

- **GIVEN** the `lkai` executable built on macOS 26 or later
- **WHEN** `lkai --provider bogus -m x -p hi` runs
- **THEN** stderr's first line starts with `Error: ` and contains `bogus`
- **AND** stdout is empty
- **AND** the process exits with status 64

### Requirement: Codex access token expiry check

For the provider `codex`, `lkai` SHALL read the resolved API key as an access token, as the codex-provider capability's "Access token claims" requirement defines, and SHALL report rule 11 of "Input validation failures" when the token has an expiration that is not later than 5 minutes after the current time, so that a token that expires while the request reaches the service is rejected before it is sent. The message SHALL state that the token has expired or expires within 5 minutes, and SHALL contain the expiration as an ISO 8601 UTC date and time without fractional seconds, such as `1970-01-01T00:00:01Z`, the environment variable `LKAI_CODEX_ACCESS_TOKEN`, and `tokens.access_token`, in both output languages, and SHALL NOT contain the token. When the token has no expiration, `lkai` SHALL send the request and leave the decision to the service. For every other provider, `lkai` SHALL NOT check the API key for an expiration. `lkai` SHALL NOT read any file of the Codex CLI and SHALL NOT refresh the access token.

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

#### Scenario: Reject a token that expires within 5 minutes

- **GIVEN** the provider `codex` and the access token `eyJhbGciOiJub25lIn0.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln`, which expires at 2100-01-01T00:00:00Z
- **WHEN** `lkai` checks the token at the current time listed
- **THEN** the outcome is the one listed

##### Example: expiry margin

| Current time | Outcome |
| ------------ | ------- |
| 2099-12-31T23:55:01Z (299 seconds before the expiration) | rule 11 is reported with the expiration 2100-01-01T00:00:00Z |
| 2099-12-31T23:55:00Z (300 seconds before the expiration) | rule 11 is reported with the expiration 2100-01-01T00:00:00Z |
| 2099-12-31T23:54:59Z (301 seconds before the expiration) | the token is accepted |

## ADDED Requirements

### Requirement: Missing Codex access token message

For the provider `codex`, when neither `--apiKey` nor `LKAI_CODEX_ACCESS_TOKEN` has a value, `lkai` SHALL report rule 10 of "Input validation failures" with a message that, in both output languages, names `--apiKey` and `LKAI_CODEX_ACCESS_TOKEN`, says that a Codex access token is missing, and contains `tokens.access_token`. The message SHALL NOT call the missing value an API key. For every other provider, the message of rule 10 SHALL stay as "API key resolution" defines.

#### Scenario: Report a missing Codex access token

- **GIVEN** the `lkai` executable built on macOS 26 or later and none of the environment variables listed in "environment variables" set
- **WHEN** `lkai --provider codex -m gpt-6-luna -p hi` runs
- **THEN** stderr's first line starts with `Error: ` and contains `LKAI_CODEX_ACCESS_TOKEN`, `--apiKey` and `tokens.access_token`
- **AND** stdout is empty
- **AND** the process exits with status 64

#### Scenario: Translate the missing Codex access token message

- **GIVEN** the provider `codex` and no value for `--apiKey` or `LKAI_CODEX_ACCESS_TOKEN`
- **WHEN** the message of the input validation failure is produced in the output language listed
- **THEN** it contains the text listed

##### Example: missing token messages

| Output language | Contains |
| --------------- | -------- |
| `en` | `access token`, `--apiKey`, `LKAI_CODEX_ACCESS_TOKEN`, `tokens.access_token` |
| `zh-Hant` | `access token`, `--apiKey`, `LKAI_CODEX_ACCESS_TOKEN`, `tokens.access_token` |
