## MODIFIED Requirements

### Requirement: Translated command text

The following text SHALL be looked up in the String Catalog localization that matches the output language, `en` for `en-US` and `zh-Hant` for `zh-TW`, independently of the system's preferred languages: the command's abstract and discussion, the help text of every option that `lkai` declares, including where an error's `Help:` line repeats it, the messages of the input validation failures, the incomplete answer warnings and the answer write failure defined by the cli-chat capability, and the description of an `LKAIError`, which comes from the `LKAICore` String Catalog. The only exception is `LKAIError.invalidAPIKey` when the credential in use is an access token: its description SHALL come from the `LKAIKitCLI` String Catalog and SHALL name the access token, because the `LKAICore` text names only an API key. The `Error: `, `Warning: `, `Details: ` and `Help:` prefixes and the `Details: ` content SHALL NOT be translated. Every string that `LKAIKitCLI` looks up SHALL have a non-empty `en` and `zh-Hant` value in its String Catalog.

#### Scenario: Use English by default even on a Chinese system

- **GIVEN** a macOS system whose preferred languages start with `zh-Hant`
- **WHEN** `lkai -h` runs
- **THEN** stdout contains the `en` abstract that the `LKAIKitCLI` String Catalog defines

#### Scenario: Translate a validation failure

- **GIVEN** the `lkai` executable built on macOS 26 or later
- **WHEN** `lkai --output-language zh-TW -m x -p hi` runs
- **THEN** stderr's first line is `Error: ` followed by the `zh-Hant` message that the `LKAIKitCLI` String Catalog defines for a missing `--provider`
- **AND** the process exits with status 64

#### Scenario: Translate an error from the AI service

- **GIVEN** the output language `zh-TW`
- **AND** the credential in use is an API key
- **WHEN** the chat call fails with `LKAIError.invalidAPIKey`
- **THEN** stderr's first line is `Error: ` followed by the `zh-Hant` value of the `LKAICore` String Catalog key `error.lkai.invalidAPIKey`
- **AND** the process exits with status 1

#### Scenario: Explain a rejected access token

- **GIVEN** the credential in use is an access token from `LKAI_ANTHROPIC_ACCESS_TOKEN`
- **WHEN** the chat call fails with `LKAIError.invalidAPIKey`
- **THEN** stderr's first line is `Error: ` followed by the text in the output language that the `LKAIKitCLI` String Catalog defines for a rejected access token
- **AND** the process exits with status 1

#### Scenario: Translate an incomplete answer warning

- **GIVEN** the output language `zh-TW`
- **WHEN** the chat call ends with the finish reason `maxOutputTokens`
- **THEN** stderr's first line is `Warning: ` followed by the `zh-Hant` warning that the `LKAIKitCLI` String Catalog defines for that finish reason
- **AND** the process exits with status 2

#### Scenario: Provide both translations for every CLI string

- **GIVEN** the `LKAIKitCLI` String Catalog
- **WHEN** every string that `LKAIKitCLI` looks up is resolved in `en` and in `zh-Hant`
- **THEN** each result is non-empty and differs from its key
