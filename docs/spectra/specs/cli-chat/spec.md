# cli-chat Specification

## Purpose

The cli-chat capability defines how the `lkai` root command turns command-line input into one chat request against Anthropic, OpenAI or Google Gemini, and how it reports the answer, an incomplete answer or a failure through stdout, stderr and the exit status, so that CI/CD pipelines can consume the result.

## Requirements

### Requirement: Help when no chat option is given

When `lkai` runs without any of the options `--provider`, `-m`/`--model`, `-p`/`--prompt` and `-f`/`--prompt-file`, it SHALL print the usage information to stdout, SHALL print nothing to stderr, SHALL NOT send any chat request, and SHALL exit with status 0. Other options given alone with values that swift-argument-parser accepts, such as `--stream`, `--apiKey`, `--max-output-tokens`, `--timeout` or `--output-language`, SHALL NOT change this behavior. When the version flag or the help flag is given, or swift-argument-parser rejects the input, the requirement that covers that case applies instead of this requirement.

#### Scenario: Only a non-chat option is given

- **GIVEN** the `lkai` executable built on macOS 26 or later
- **WHEN** `lkai --stream` runs
- **THEN** stdout contains `USAGE: lkai`
- **AND** stderr is empty
- **AND** no chat request is sent
- **AND** the process exits with status 0


<!-- @trace
source: add-cli-chat-command
updated: 2026-11-23
code:
  - Package.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/LKAILocalization.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/LKAICommandOutput.swift
  - Sources/LKAIKitCLI/LKAIError+Details.swift
  - Sources/LKAIKitCLI/LKAIOutputLanguage.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAICoreTests/LKAILocalizationTests.swift
  - Tests/LKAIKitCLITests/ChatRunRecorder.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandOutputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitCLITests/LKAIErrorDetailsTests.swift
  - Tests/LKAIKitCLITests/LKAIOutputLanguageTests.swift
  - Tests/LKAIKitCLITests/MockChatClient.swift
  - docs/adding-a-provider.md
-->

---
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


<!-- @trace
source: add-chat-effort
updated: 2026-12-06
code:
  - AGENTS.md
  - README.md
  - Sources/LKAIAnthropic/LKAnthropicClient.swift
  - Sources/LKAIAnthropic/LKAnthropicMessagesRequestBody.swift
  - Sources/LKAICore/Chat/LKAIChatRequest.swift
  - Sources/LKAICore/Chat/LKAIEffort.swift
  - Sources/LKAIGemini/LKGeminiInteractionsRequestBody.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientLiveTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift
  - Tests/LKAICoreTests/Chat/LKAIChatRequestTests.swift
  - Tests/LKAICoreTests/Chat/LKAIEffortTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientErrorTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientLiveTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift
  - docs/adding-a-provider.md
-->

---
### Requirement: Prompt sources

`lkai` SHALL take the prompt from exactly one of `-p`/`--prompt` and `-f`/`--prompt-file`. A prompt file SHALL be accepted only when its path extension, compared case-insensitively, is `txt` or `md`, and its content SHALL be read as UTF-8. A prompt that is empty or consists only of whitespace and line terminators SHALL be rejected, whichever option supplied it. A prompt text that begins with `-` followed by at least one more character, passed as the separate argument after `-p` or `--prompt`, SHALL be rejected by swift-argument-parser with exit status 64; the same text SHALL be accepted when passed as `--prompt=<text>` or through `--prompt-file`, and the help text of `--prompt` SHALL name these two alternatives in both output languages. A prompt that is exactly `-` SHALL be accepted as the separate argument.

#### Scenario: Check the prompt file extension

- **GIVEN** a readable UTF-8 file with non-blank content at the given path
- **WHEN** `lkai` runs with `--prompt-file <path>` and otherwise valid input
- **THEN** the file is accepted or rejected as listed

##### Example: prompt file paths

| Path | Result |
| ---- | ------ |
| `notes.txt` | accepted |
| `README.MD` | accepted |
| `docs/plan.Md` | accepted |
| `prompt.markdown` | rejected |
| `prompt` | rejected |
| `prompt.txt.bak` | rejected |

#### Scenario: Reject a blank prompt

- **GIVEN** otherwise valid input
- **WHEN** `lkai` runs with the blank prompt source listed
- **THEN** the input is rejected as described in "Input validation failures"
- **AND** stderr's first line contains the token listed

##### Example: blank prompt sources

| Prompt source | Token in the message |
| ------------- | -------------------- |
| `--prompt` set to a string made only of spaces, tabs and LF characters | `--prompt` |
| `--prompt-file blank.md`, where `blank.md` contains only spaces and LF characters | `blank.md` |

#### Scenario: Pass a prompt that begins with a dash

- **GIVEN** otherwise valid input
- **WHEN** `lkai` runs with the prompt arguments listed
- **THEN** the result is the one listed

##### Example: dash-prefixed prompt text

| Prompt arguments | Result |
| ---------------- | ------ |
| `-p "- item"` | exit status 64, stderr's first line is `Error: Missing value for '-p <prompt>'` |
| `-p "--- a/file"` | exit status 64, stderr's first line is `Error: Invalid option: --- a/file` |
| `-p -` | accepted, the message text is `-` |
| `"--prompt=- item"` | accepted, the message text is `- item` |
| `"--prompt=--- a/file"` | accepted, the message text is `--- a/file` |

#### Scenario: Name the alternatives in the prompt help

- **GIVEN** the output language listed
- **WHEN** the help of `lkai` is generated
- **THEN** the help text of `--prompt` contains `--prompt=` and `--prompt-file`

##### Example: help languages

| Output language |
| --------------- |
| `en-US` |
| `zh-TW` |


<!-- @trace
source: add-cli-chat-command
updated: 2026-11-23
code:
  - Package.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/LKAILocalization.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/LKAICommandOutput.swift
  - Sources/LKAIKitCLI/LKAIError+Details.swift
  - Sources/LKAIKitCLI/LKAIOutputLanguage.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAICoreTests/LKAILocalizationTests.swift
  - Tests/LKAIKitCLITests/ChatRunRecorder.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandOutputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitCLITests/LKAIErrorDetailsTests.swift
  - Tests/LKAIKitCLITests/LKAIOutputLanguageTests.swift
  - Tests/LKAIKitCLITests/MockChatClient.swift
  - docs/adding-a-provider.md
-->

---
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


<!-- @trace
source: add-codex-provider
updated: 2026-12-05
code:
  - .github/workflows/ci.yml
  - AGENTS.md
  - README.md
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIGemini/LKGeminiClient.swift
  - Sources/LKAIGemini/LKGeminiErrorBody.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAIClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexAccessToken.swift
  - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Sources/LKAITestSupport/LKAIMockHTTPClient.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTestSupport.swift
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIOpenAITests/LKAIServerSentEvent+OpenAIEvents.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientTestSupport.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexAccessTokenTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientStreamTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTestSupport.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift
  - Tests/LKAITestSupportTests/LKAIMockHTTPClientTests.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
### Requirement: Network timeout

`lkai` SHALL accept `--timeout <seconds>`, an integer that SHALL be at least 1 and is 60 when the option is not given. It SHALL use the value as the longest time to wait without receiving any data from the AI service, both before the response starts and between two pieces of the response, by setting it as the request timeout interval of the ephemeral `URLSession` configuration. When the time elapses, the chat call fails with `transport(underlying: URLError(.timedOut))`, which is reported as described in "Service failure reporting".

#### Scenario: Configure the timeout

- **GIVEN** otherwise valid input
- **WHEN** `lkai` runs with the timeout arguments listed
- **THEN** the request timeout interval of the session configuration used for the request is the value listed

##### Example: timeout values

| Timeout arguments | Request timeout interval |
| ----------------- | ------------------------ |
| none | 60 seconds |
| `--timeout 300` | 300 seconds |
| `--timeout 1` | 1 second |

#### Scenario: Report a timeout

- **GIVEN** the output language `en-US`
- **WHEN** the chat call fails with `transport(underlying: URLError(.timedOut))`
- **THEN** stderr's second line is exactly `Details: URLError -1001`
- **AND** the process exits with status 1


<!-- @trace
source: add-cli-chat-command
updated: 2026-11-23
code:
  - Package.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/LKAILocalization.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/LKAICommandOutput.swift
  - Sources/LKAIKitCLI/LKAIError+Details.swift
  - Sources/LKAIKitCLI/LKAIOutputLanguage.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAICoreTests/LKAILocalizationTests.swift
  - Tests/LKAIKitCLITests/ChatRunRecorder.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandOutputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitCLITests/LKAIErrorDetailsTests.swift
  - Tests/LKAIKitCLITests/LKAIOutputLanguageTests.swift
  - Tests/LKAIKitCLITests/MockChatClient.swift
  - docs/adding-a-provider.md
-->

---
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


<!-- @trace
source: fix-codex-review-findings
updated: 2026-12-05
code:
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - docs/adding-a-provider.md
-->

---
### Requirement: Invoke output

Without `--stream`, `lkai` SHALL wait until the whole answer is complete and only then write the answer text to stdout. When the text is not empty and its last byte in UTF-8 is not LF, it SHALL write one LF after the text. Nothing else SHALL be written to stdout. When the finish reason is `completed` and every write to stdout succeeds, stderr SHALL be empty and the process SHALL exit with status 0. A failed write to stdout is handled as described in "Answer write failure".

#### Scenario: Print the complete answer

- **GIVEN** the chat call completes with the finish reason `completed` and the text listed
- **WHEN** `lkai` runs without `--stream`
- **THEN** stdout is exactly the output listed
- **AND** stderr is empty
- **AND** the process exits with status 0

##### Example: trailing line terminator

| Answer text | stdout |
| ----------- | ------ |
| `Hello` | `Hello` followed by an LF |
| `Hello` followed by an LF | `Hello` followed by an LF |
| `Hello` followed by a CR and an LF | `Hello` followed by a CR and an LF |
| empty | empty |


<!-- @trace
source: add-cli-chat-command
updated: 2026-11-23
code:
  - Package.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/LKAILocalization.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/LKAICommandOutput.swift
  - Sources/LKAIKitCLI/LKAIError+Details.swift
  - Sources/LKAIKitCLI/LKAIOutputLanguage.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAICoreTests/LKAILocalizationTests.swift
  - Tests/LKAIKitCLITests/ChatRunRecorder.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandOutputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitCLITests/LKAIErrorDetailsTests.swift
  - Tests/LKAIKitCLITests/LKAIOutputLanguageTests.swift
  - Tests/LKAIKitCLITests/MockChatClient.swift
  - docs/adding-a-provider.md
-->

---
### Requirement: Stream output

With `--stream`, `lkai` SHALL write each text delta to stdout as soon as it is received, before reading the next stream event. After the stream ends, whether it finishes or fails, `lkai` SHALL write one LF when at least one byte was written and the last written byte is not LF. Nothing else SHALL be written to stdout. When the finish reason is `completed` and every write to stdout succeeds, stderr SHALL be empty and the process SHALL exit with status 0. A failed write to stdout is handled as described in "Answer write failure". When the stream ends without a finish event and without an error, `lkai` SHALL report it as `invalidResponse(reason: "Stream ended before a finish event")`, as described in "Service failure reporting".

#### Scenario: Write deltas as they arrive

- **GIVEN** a stream that yields the text deltas `Hel` and `lo`, then a finish event with the reason `completed`
- **WHEN** `lkai --stream` handles the stream
- **THEN** `Hel` is written to stdout before the second event is read
- **AND** stdout is exactly `Hello` followed by an LF
- **AND** the process exits with status 0

#### Scenario: Apply the trailing line terminator rule to a stream

- **GIVEN** a stream that yields the text deltas listed, then a finish event with the reason `completed`
- **WHEN** `lkai --stream` handles the stream
- **THEN** stdout is exactly the output listed

##### Example: streamed line terminators

| Text deltas | stdout |
| ----------- | ------ |
| `Hel`, `lo` | `Hello` followed by an LF |
| `Hel`, `lo` followed by an LF | `Hello` followed by an LF |
| `Hel`, `lo` followed by a CR and an LF | `Hello` followed by a CR and an LF |
| `Hel`, an empty string | `Hel` followed by an LF |
| none | empty |

#### Scenario: Report a stream that ends without a finish event

- **GIVEN** the output language `en-US`
- **AND** a stream that yields the text delta `Hel` and then ends without a finish event or an error
- **WHEN** `lkai --stream` handles the stream
- **THEN** stdout is exactly `Hel` followed by an LF
- **AND** stderr's second line is exactly `Details: Stream ended before a finish event`
- **AND** the process exits with status 1


<!-- @trace
source: add-cli-chat-command
updated: 2026-11-23
code:
  - Package.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/LKAILocalization.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/LKAICommandOutput.swift
  - Sources/LKAIKitCLI/LKAIError+Details.swift
  - Sources/LKAIKitCLI/LKAIOutputLanguage.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAICoreTests/LKAILocalizationTests.swift
  - Tests/LKAIKitCLITests/ChatRunRecorder.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandOutputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitCLITests/LKAIErrorDetailsTests.swift
  - Tests/LKAIKitCLITests/LKAIOutputLanguageTests.swift
  - Tests/LKAIKitCLITests/MockChatClient.swift
  - docs/adding-a-provider.md
-->

---
### Requirement: Incomplete answer reporting

When the finish event's reason is anything other than `completed`, `lkai` SHALL still write the answer text to stdout as described for the output mode in use, SHALL write a warning to stderr whose first line starts with `Warning: `, and SHALL exit with status 2. When a write to stdout fails, "Answer write failure" applies instead of this requirement.

#### Scenario: Warn about an answer that stopped early

- **GIVEN** the output language `en-US`
- **AND** the chat call ends with the finish reason listed and the text `Partial`
- **WHEN** `lkai` runs with and without `--stream`
- **THEN** stdout is exactly `Partial` followed by an LF in both modes
- **AND** stderr's first line starts with `Warning: ` and contains the token listed
- **AND** the process exits with status 2

##### Example: finish reasons

| Finish reason | Token in the warning |
| ------------- | -------------------- |
| `maxOutputTokens` | `--max-output-tokens` |
| `contextWindowExceeded` | `context window` |


<!-- @trace
source: add-cli-chat-command
updated: 2026-11-23
code:
  - Package.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/LKAILocalization.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/LKAICommandOutput.swift
  - Sources/LKAIKitCLI/LKAIError+Details.swift
  - Sources/LKAIKitCLI/LKAIOutputLanguage.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAICoreTests/LKAILocalizationTests.swift
  - Tests/LKAIKitCLITests/ChatRunRecorder.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandOutputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitCLITests/LKAIErrorDetailsTests.swift
  - Tests/LKAIKitCLITests/LKAIOutputLanguageTests.swift
  - Tests/LKAIKitCLITests/MockChatClient.swift
  - docs/adding-a-provider.md
-->

---
### Requirement: Service failure reporting

When the chat call fails with an `LKAIError`, `lkai` SHALL write to stderr a first line that is `Error: ` followed by the error's description in the output language. When the error carries technical detail, it SHALL write a second line that is `Details: ` followed by the detail listed below, untranslated, with every occurrence of the API key in use replaced by `[REDACTED]`. Apart from that replacement, the detail SHALL be written as the provider gave it, so a detail that contains LF or CR characters spans more than one line of stderr. It SHALL NOT print the usage information, and SHALL exit with status 1. Without `--stream`, stdout SHALL be empty. With `--stream`, stdout SHALL contain only the text received before the failure, followed by the line terminator rule of "Stream output". When a write to stdout fails, "Answer write failure" applies instead of this requirement.

#### Scenario: Report the error and its detail

- **GIVEN** the output language `en-US`
- **WHEN** the chat call fails with the error listed, without `--stream`
- **THEN** stderr's first line is `Error: ` followed by the `en` description of that error
- **AND** stderr's second line is the one listed, or stderr has only one line when none is listed
- **AND** stdout is empty
- **AND** the process exits with status 1

##### Example: detail lines

| Error | Second line of stderr |
| ----- | --------------------- |
| `invalidRequest(message: "model not found")` | `Details: model not found` |
| `invalidRequest(message: nil)` | none |
| `refused(detail: "cyber")` | `Details: cyber` |
| `refused(detail: nil)` | none |
| `invalidResponse(reason: "Stream ended before a finish event")` | `Details: Stream ended before a finish event` |
| `transport(underlying: URLError(.timedOut))` | `Details: URLError -1001` |
| `rateLimited(retryAfter: .seconds(30))` | `Details: retry after 30 seconds` |
| `rateLimited(retryAfter: nil)` | none |
| `serviceUnavailable(statusCode: 503, retryAfter: nil)` | `Details: status 503` |
| `serviceUnavailable(statusCode: 529, retryAfter: .seconds(10))` | `Details: status 529, retry after 10 seconds` |
| `invalidAPIKey`, `permissionDenied`, `quotaExceeded`, `cancelled` | none |

#### Scenario: Redact the API key in the detail

- **GIVEN** the API key in use is `sk-secret-123`
- **WHEN** the chat call fails with `invalidRequest(message: "Incorrect API key provided: sk-secret-123")`
- **THEN** stderr's second line is exactly `Details: Incorrect API key provided: [REDACTED]`
- **AND** stderr does not contain `sk-secret-123`

#### Scenario: Keep a multi-line detail as received

- **GIVEN** the output language `en-US`
- **WHEN** the chat call fails with `invalidRequest(message:)` whose message is `first`, an LF and `second`, without `--stream`
- **THEN** stderr is exactly `Error: ` followed by the `en` description of `invalidRequest`, an LF, `Details: first`, an LF, `second` and an LF
- **AND** the process exits with status 1

#### Scenario: Keep partial streamed text on failure

- **GIVEN** a stream that yields the text delta `Hel`, then fails with `serviceUnavailable(statusCode: 500, retryAfter: nil)`
- **WHEN** `lkai --stream` handles the stream
- **THEN** stdout is exactly `Hel` followed by an LF
- **AND** that LF is written to stdout before anything is written to stderr
- **AND** stderr's first line starts with `Error: `
- **AND** the process exits with status 1

#### Scenario: Fail a stream before any text

- **GIVEN** a stream that fails with `serviceUnavailable(statusCode: 500, retryAfter: nil)` before yielding any text
- **WHEN** `lkai --stream` handles the stream
- **THEN** stdout is empty
- **AND** the process exits with status 1


<!-- @trace
source: add-cli-chat-command
updated: 2026-11-23
code:
  - Package.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/LKAILocalization.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/LKAICommandOutput.swift
  - Sources/LKAIKitCLI/LKAIError+Details.swift
  - Sources/LKAIKitCLI/LKAIOutputLanguage.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAICoreTests/LKAILocalizationTests.swift
  - Tests/LKAIKitCLITests/ChatRunRecorder.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandOutputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitCLITests/LKAIErrorDetailsTests.swift
  - Tests/LKAIKitCLITests/LKAIOutputLanguageTests.swift
  - Tests/LKAIKitCLITests/MockChatClient.swift
  - docs/adding-a-provider.md
-->

---
### Requirement: Answer write failure

When a write to stdout fails with an error while `lkai` writes the answer text, a text delta or the trailing LF, `lkai` SHALL stop writing the answer, and with `--stream` it SHALL NOT read another stream event. It SHALL write to stderr a first line that is `Error: ` followed by the answer write failure message in the output language, and a second line that is `Details: ` followed by the error's domain, a space and the error's code, untranslated, for example `Details: NSCocoaErrorDomain 640`. It SHALL NOT write a `Warning: ` line, even when the finish reason is not `completed`, and SHALL exit with status 1. A failed write to stderr SHALL be ignored. When stdout is a pipe whose reading end has closed, the operating system terminates the process with SIGPIPE before any write error is reported, so that case is outside this requirement.

#### Scenario: Report a failed write of the answer

- **GIVEN** the output language `en-US`
- **AND** the chat call completes with the finish reason `completed` and the text `Hello`
- **AND** the write listed fails with `CocoaError(.fileWriteOutOfSpace)`
- **WHEN** `lkai` runs without `--stream`
- **THEN** stderr's first line is `Error: ` followed by the `en` answer write failure message
- **AND** stderr's second line is exactly `Details: NSCocoaErrorDomain 640`
- **AND** the process exits with status 1

##### Example: failing writes

| Failing write | Writes attempted to stdout |
| ------------- | -------------------------- |
| the answer text `Hello` | `Hello` |
| the trailing LF | `Hello`, then an LF |

#### Scenario: Stop reading the stream after a failed write

- **GIVEN** a stream that yields the text deltas `Hel` and `lo`, then a finish event with the reason `completed`
- **AND** the write of `Hel` to stdout fails with `CocoaError(.fileWriteOutOfSpace)`
- **WHEN** `lkai --stream` handles the stream
- **THEN** only the first stream event is read
- **AND** no LF is written after the failed write
- **AND** stderr's second line is exactly `Details: NSCocoaErrorDomain 640`
- **AND** the process exits with status 1

#### Scenario: Report a failed write instead of a warning

- **GIVEN** the chat call ends with the finish reason `maxOutputTokens` and the text `Partial`
- **AND** the write of `Partial` to stdout fails with `CocoaError(.fileWriteOutOfSpace)`
- **WHEN** `lkai` runs with and without `--stream`
- **THEN** stderr's first line starts with `Error: `
- **AND** no line of stderr starts with `Warning: `
- **AND** the process exits with status 1

#### Scenario: Report a failed write of the trailing LF in a stream

- **GIVEN** the output language `en-US`
- **AND** a stream that yields the text deltas `Hel` and `lo`, then ends as listed
- **AND** the write of the trailing LF to stdout fails with `CocoaError(.fileWriteOutOfSpace)`
- **WHEN** `lkai --stream` handles the stream
- **THEN** the writes attempted to stdout are `Hel`, `lo`, then an LF
- **AND** stderr is exactly `Error: ` followed by the `en` answer write failure message, an LF, `Details: NSCocoaErrorDomain 640` and an LF
- **AND** the process exits with status 1

##### Example: stream endings

| Stream ending |
| ------------- |
| a finish event with the reason `completed` |
| fails with `serviceUnavailable(statusCode: 500, retryAfter: nil)` |

<!-- @trace
source: add-cli-chat-command
updated: 2026-11-23
code:
  - Package.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/LKAILocalization.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/LKAICommandOutput.swift
  - Sources/LKAIKitCLI/LKAIError+Details.swift
  - Sources/LKAIKitCLI/LKAIOutputLanguage.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAICoreTests/Chat/LKAIErrorTests.swift
  - Tests/LKAICoreTests/LKAILocalizationTests.swift
  - Tests/LKAIKitCLITests/ChatRunRecorder.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandOutputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitCLITests/LKAIErrorDetailsTests.swift
  - Tests/LKAIKitCLITests/LKAIOutputLanguageTests.swift
  - Tests/LKAIKitCLITests/MockChatClient.swift
  - docs/adding-a-provider.md
-->

---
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


<!-- @trace
source: fix-codex-review-findings
updated: 2026-12-05
code:
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - docs/adding-a-provider.md
-->

---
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

<!-- @trace
source: fix-codex-review-findings
updated: 2026-12-05
code:
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAICodexClient.swift
  - Sources/LKAIOpenAI/LKOpenAICodexErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - docs/adding-a-provider.md
-->

---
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

<!-- @trace
source: add-chat-effort
updated: 2026-12-06
code:
  - AGENTS.md
  - README.md
  - Sources/LKAIAnthropic/LKAnthropicClient.swift
  - Sources/LKAIAnthropic/LKAnthropicMessagesRequestBody.swift
  - Sources/LKAICore/Chat/LKAIChatRequest.swift
  - Sources/LKAICore/Chat/LKAIEffort.swift
  - Sources/LKAIGemini/LKGeminiInteractionsRequestBody.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientLiveTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift
  - Tests/LKAICoreTests/Chat/LKAIChatRequestTests.swift
  - Tests/LKAICoreTests/Chat/LKAIEffortTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientErrorTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientLiveTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientLiveTests.swift
  - Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift
  - docs/adding-a-provider.md
-->