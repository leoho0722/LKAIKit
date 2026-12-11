## ADDED Requirements

### Requirement: Release fallback provider

`release.sh` SHALL read the environment variables `LKAI_RELEASE_FALLBACK_PROVIDER` and `LKAI_RELEASE_FALLBACK_MODEL` in the step that resolves the provider and the model, before any AI request. When both are empty or unset, the run SHALL have no fallback and SHALL behave as it does when neither variable exists. When exactly one of them is empty or unset, the run SHALL fail in that step before any AI request, with a message that names `LKAI_RELEASE_FALLBACK_PROVIDER` and `LKAI_RELEASE_FALLBACK_MODEL`. When both are non-empty and equal the resolved provider and model, the run SHALL have no fallback and SHALL write one warning line that says that the fallback is not used in this run. Otherwise the fallback SHALL be enabled with these two values, which `release.sh` SHALL pass to `lkai` unchanged without checking them.

When the fallback is enabled and `lkai` exits with a status other than 0 and 2 for a request sent with the provider and the model, whether it is the release notes request of "Release repair", the bump level request or the release notes request, `release.sh` SHALL write the stderr of that attempt as it writes the stderr of any request, SHALL then write one warning line that names the step, the provider, the model, the exit status, the fallback provider and the fallback model, and SHALL then run `lkai` once more with the fallback provider and the fallback model, the same prompt file and the same other options. The exit status and the stdout of that second attempt SHALL be the result of the request, and its stderr SHALL be written after the warning line in the same way as the stderr of the first attempt. `release.sh` SHALL NOT run a third attempt for the same request. When `lkai` exits with status 0 or 2 for the provider and the model, `release.sh` SHALL NOT run the request with the fallback. Every request SHALL be sent first with the provider and the model, whatever happened to an earlier request of the same run. A warning line SHALL start with `::warning::` when `GITHUB_ACTIONS` is `true` and with `Warning: ` otherwise, and SHALL show every CR and LF of the values it contains as visible text, so that it stays one line. The dry run mode and the release mode SHALL use the fallback in the same way.

#### Scenario: Resolve the fallback

- **GIVEN** the values of the fallback variables and the resolved provider and model listed
- **WHEN** `release.sh` resolves the provider and the model
- **THEN** the fallback is the one listed

##### Example: fallback resolution

| `LKAI_RELEASE_FALLBACK_PROVIDER` | `LKAI_RELEASE_FALLBACK_MODEL` | Resolved provider and model | Fallback |
| -------------------------------- | ----------------------------- | --------------------------- | -------- |
| not set | not set | `anthropic` / `claude-opus-5-5` | none, no warning |
| empty string | empty string | `anthropic` / `claude-opus-5-5` | none, no warning |
| `codex` | `gpt-6.2-astra` | `anthropic` / `claude-opus-5-5` | `codex` / `gpt-6.2-astra` |
| `anthropic` | `claude-sonnet-5-5` | `anthropic` / `claude-opus-5-5` | `anthropic` / `claude-sonnet-5-5` |
| `codex` | `gpt-6.2-astra` | `codex` / `gpt-6.2-astra` | none, one warning line |
| `codex` | not set | `anthropic` / `claude-opus-5-5` | rejected before any AI request, message names both variables |
| empty string | `gpt-6.2-astra` | `anthropic` / `claude-opus-5-5` | rejected before any AI request, message names both variables |

#### Scenario: The provider has no credit and the fallback answers

- **GIVEN** a version bump from the tag `0.1.0`, which has a release
- **AND** the fallback is `codex` / `gpt-6.2-astra` and the provider and model are `anthropic` / `claude-opus-5-5`
- **AND** `lkai` exits with status 1 and writes `Error: credit balance is too low` to stderr for every request sent with the provider `anthropic`, and answers `patch` and the release notes for the provider `codex`
- **WHEN** `release.sh` runs as a release
- **THEN** the bump level request and the release notes request are each run twice, first with `anthropic` / `claude-opus-5-5` and then with `codex` / `gpt-6.2-astra`, with the same prompt and the same other options
- **AND** stderr has two warning lines, each written after the stderr of the attempt that it names and before the second attempt
- **AND** the tag `0.1.1` is pushed and its release contains the release notes that the fallback wrote

#### Scenario: A missing key of the provider also uses the fallback

- **GIVEN** the fallback is `codex` / `gpt-6.2-astra`
- **AND** `lkai` exits with status 64 for every request sent with the provider `anthropic`
- **WHEN** `release.sh` runs a dry run of a version bump
- **THEN** each request is run again with `codex` / `gpt-6.2-astra`
- **AND** `release.sh` exits with status 0 when the fallback answers

#### Scenario: Another failure status also uses the fallback

- **GIVEN** the fallback is `codex` / `gpt-6.2-astra`
- **AND** `lkai` exits with status 70, a status that `lkai` does not document, for every request sent with the provider `anthropic`, and answers for the provider `codex`
- **WHEN** `release.sh` runs a dry run of a version bump
- **THEN** each request is run again with `codex` / `gpt-6.2-astra`
- **AND** `release.sh` exits with status 0

#### Scenario: An incomplete answer does not use the fallback

- **GIVEN** a version bump from the tag `0.1.0`, which has a release
- **AND** the fallback is `codex` / `gpt-6.2-astra`
- **AND** `lkai` exits with status 2 for the release notes request sent with the provider `anthropic`
- **WHEN** `release.sh` runs
- **THEN** the release notes request is run once, with the provider `anthropic`
- **AND** stderr has no warning line about the fallback
- **AND** `release.sh` exits with status 1 as described in "Failed AI request"

#### Scenario: The repair request uses the fallback

- **GIVEN** the tag `0.1.1` has no release and no commit was made after it
- **AND** the fallback is `codex` / `gpt-6.2-astra`
- **AND** `lkai` exits with status 1 for every request sent with the provider `anthropic` and answers for the provider `codex`
- **WHEN** `release.sh` runs as a release
- **THEN** the release notes request of "Release repair" is run with `anthropic` and then with `codex`
- **AND** a release exists for the tag `0.1.1` with the release notes that the fallback wrote

#### Scenario: A fallback model with a workflow command stays on one line

- **GIVEN** `GITHUB_ACTIONS` is `true`
- **AND** `LKAI_RELEASE_FALLBACK_PROVIDER` is `codex` and `LKAI_RELEASE_FALLBACK_MODEL` is `m` LF `::error::x`
- **AND** `lkai` exits with status 1 for the first request sent with the provider `anthropic`
- **WHEN** `release.sh` writes the warning line and the report
- **THEN** no line of stdout or stderr is `::error::x`
- **AND** `lkai` receives the fallback model `m` LF `::error::x` unchanged

## MODIFIED Requirements

### Requirement: Release provider and model selection

`release.sh` SHALL read four environment variables: `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_MODEL`, the choice for this run, and `LKAI_RELEASE_DEFAULT_PROVIDER` and `LKAI_RELEASE_DEFAULT_MODEL`, the default of the repository. The provider SHALL be the first non-empty value of `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_DEFAULT_PROVIDER`, or `anthropic` when both are empty or unset. When `LKAI_RELEASE_PROVIDER` is not empty, the model SHALL be `LKAI_RELEASE_MODEL`; otherwise it SHALL be the first non-empty value of `LKAI_RELEASE_MODEL` and `LKAI_RELEASE_DEFAULT_MODEL`, or `claude-opus-5-5` when both are empty or unset and `LKAI_RELEASE_DEFAULT_PROVIDER` is also empty or unset. When no model results, the run SHALL fail before any AI request, with a message that names `LKAI_RELEASE_MODEL` and `LKAI_RELEASE_DEFAULT_MODEL`. `release.sh` SHALL NOT check the provider value or the presence of an API key itself; it SHALL pass the provider and the model to `lkai` unchanged, and a rejection by `lkai` is handled as described in "Release fallback provider" and "Failed AI request". The fallback provider and model are resolved in the same step, as described in "Release fallback provider". The workflow SHALL set `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_MODEL` to the `provider` and `model` inputs of `workflow_dispatch`, which are empty on a push, SHALL set `LKAI_RELEASE_DEFAULT_PROVIDER`, `LKAI_RELEASE_DEFAULT_MODEL`, `LKAI_RELEASE_FALLBACK_PROVIDER` and `LKAI_RELEASE_FALLBACK_MODEL` to the repository variables of the same names, and SHALL pass the repository secrets `LKAI_ANTHROPIC_API_KEY`, `LKAI_OPENAI_API_KEY`, `LKAI_GEMINI_API_KEY` and `LKAI_CODEX_ACCESS_TOKEN` to `release.sh` as environment variables of the same names.

#### Scenario: Resolve the provider and the model

- **GIVEN** the values of the four variables listed
- **WHEN** `release.sh` resolves the provider and the model
- **THEN** the result is the one listed

##### Example: provider and model resolution

| `LKAI_RELEASE_PROVIDER` | `LKAI_RELEASE_MODEL` | `LKAI_RELEASE_DEFAULT_PROVIDER` | `LKAI_RELEASE_DEFAULT_MODEL` | Provider | Model |
| ----------------------- | -------------------- | ------------------------------- | ---------------------------- | -------- | ----- |
| not set | not set | not set | not set | `anthropic` | `claude-opus-5-5` |
| empty string | empty string | `openai` | `gpt-6-luna` | `openai` | `gpt-6-luna` |
| `google` | empty string | `anthropic` | `claude-sonnet-5-5` | rejected, message names `LKAI_RELEASE_MODEL` and `LKAI_RELEASE_DEFAULT_MODEL` | none |
| `openai` | `gpt-6-luna` | `anthropic` | `claude-sonnet-5-5` | `openai` | `gpt-6-luna` |
| empty string | `claude-sonnet-5-5` | not set | not set | `anthropic` | `claude-sonnet-5-5` |
| not set | not set | not set | `claude-sonnet-5-5` | `anthropic` | `claude-sonnet-5-5` |
| not set | not set | `openai` | not set | rejected, message names `LKAI_RELEASE_MODEL` and `LKAI_RELEASE_DEFAULT_MODEL` | none |
| `gemini` | `x` | not set | not set | `gemini`, then rejected by `lkai` | `x` |

#### Scenario: Map the workflow inputs and repository variables

- **GIVEN** a push to `main`, with the repository variables `LKAI_RELEASE_DEFAULT_PROVIDER` set to `openai` and `LKAI_RELEASE_DEFAULT_MODEL` set to `gpt-6-luna`
- **WHEN** the release workflow sets the environment of `release.sh`
- **THEN** `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_MODEL` are empty
- **AND** `LKAI_RELEASE_DEFAULT_PROVIDER` is `openai` and `LKAI_RELEASE_DEFAULT_MODEL` is `gpt-6-luna`

#### Scenario: Map the fallback variables and the Codex token

- **GIVEN** the repository variables `LKAI_RELEASE_FALLBACK_PROVIDER` set to `codex` and `LKAI_RELEASE_FALLBACK_MODEL` set to `gpt-6.2-astra`, and the repository secret `LKAI_CODEX_ACCESS_TOKEN`
- **WHEN** the release workflow sets the environment of `release.sh`
- **THEN** `LKAI_RELEASE_FALLBACK_PROVIDER` is `codex` and `LKAI_RELEASE_FALLBACK_MODEL` is `gpt-6.2-astra`
- **AND** `LKAI_CODEX_ACCESS_TOKEN` has the value of the secret of the same name

#### Scenario: lkai rejects the provider

- **GIVEN** `LKAI_RELEASE_PROVIDER` is `gemini` and `LKAI_RELEASE_MODEL` is `x`
- **AND** the fallback is not enabled
- **WHEN** `release.sh` sends its first AI request
- **THEN** `lkai` exits with status 64
- **AND** `release.sh` exits with status 1 as described in "Failed AI request"

### Requirement: Failed AI request

The result of the bump level request or a release notes request SHALL be the exit status of its last attempt: its only attempt when no fallback is used for it, or the attempt with the fallback described in "Release fallback provider". When that status is not 0, including status 2 for an incomplete answer and status 64 for an input that `lkai` rejects, the run SHALL fail at that point and SHALL keep the stderr of every attempt of that request in its own stderr; when the request was run with the fallback, the error message SHALL name the provider, the model, the fallback provider and the fallback model. The run SHALL NOT change any file, create any commit or tag, push, or create any release other than one that "Release repair" created earlier in the same run.

#### Scenario: The AI service rejects the request

- **GIVEN** a version bump from the tag `0.1.0`, which has a release
- **AND** `lkai` exits with status 1 for the bump level request and writes `Error: test failure` to stderr
- **WHEN** `release.sh` runs
- **THEN** it exits with status 1 and its stderr contains `Error: test failure`
- **AND** `Sources/LKAICore/LKAIKitInfo.swift` is unchanged, no commit is pushed, and no tag or release is created

#### Scenario: The release notes are cut off

- **GIVEN** a version bump from the tag `0.1.0`, which has a release
- **AND** `lkai` exits with status 2 for the release notes request
- **WHEN** `release.sh` runs
- **THEN** it exits with status 1
- **AND** no tag or release is created

#### Scenario: A request fails after a repair

- **GIVEN** the tag `0.1.1` has no release and a commit that changes `Sources/` was merged after it
- **AND** the release notes request for the repair succeeds and the bump level request fails
- **WHEN** `release.sh` runs as a release
- **THEN** a release exists for the tag `0.1.1`
- **AND** `release.sh` exits with status 1 without creating a commit, the tag `0.1.2` or another release

#### Scenario: The fallback also fails

- **GIVEN** a version bump from the tag `0.1.0`, which has a release
- **AND** the fallback is `codex` / `gpt-6.2-astra` and the provider and model are `anthropic` / `claude-opus-5-5`
- **AND** `lkai` exits with status 1 and writes `Error: credit balance is too low` for the bump level request sent with `anthropic`, and exits with status 64 and writes `Error: token expired` for the one sent with `codex`
- **WHEN** `release.sh` runs
- **THEN** it exits with status 1 and its stderr contains `Error: credit balance is too low` and `Error: token expired`
- **AND** the error message names `anthropic`, `claude-opus-5-5`, `codex` and `gpt-6.2-astra`
- **AND** `Sources/LKAICore/LKAIKitInfo.swift` is unchanged, no commit is pushed, and no tag or release is created

### Requirement: Run report

At every exit after the mode is chosen, `release.sh` SHALL print a report to stdout that names the mode, the provider and the model when they are resolved, the plan when one was chosen, and the previous version and the next version when they are known. When the fallback is enabled, the report SHALL also name the fallback provider and the fallback model; when one or more requests were run with the fallback, the report SHALL name the steps of those requests in the order in which they were run. A report of a run without a fallback SHALL contain no line about a fallback. A report of a run that ends with status 0 SHALL also contain the release notes of every release it created or, in the dry run mode, would create; a report of a failed run SHALL also name the step that failed. When the environment variable `GITHUB_STEP_SUMMARY` names a file, `release.sh` SHALL append the same report to that file.

#### Scenario: Report a release in the job summary

- **GIVEN** a run that releases `0.1.1` in GitHub Actions
- **WHEN** the run ends
- **THEN** the job summary shows the mode, the plan, `0.1.0`, `0.1.1`, the provider, the model and the release notes

#### Scenario: Report nothing to release

- **GIVEN** a run whose plan is nothing to release
- **WHEN** the run ends with status 0
- **THEN** the job summary says that there is nothing to release

#### Scenario: Report a failed run

- **GIVEN** a version bump from the tag `0.1.0`, which has a release, whose bump level request fails
- **WHEN** the run ends with status 1
- **THEN** the job summary names the plan and says that the bump level request failed

#### Scenario: Report a failure before the version is read

- **GIVEN** `LKAI_RELEASE_PROVIDER` is `google` and `LKAI_RELEASE_MODEL` is empty
- **WHEN** the run ends with status 1
- **THEN** the job summary names the mode and says that resolving the provider and the model failed

#### Scenario: Report the requests that used the fallback

- **GIVEN** a run that releases `0.1.1` in GitHub Actions with the fallback `codex` / `gpt-6.2-astra`
- **AND** the bump level request and the release notes request were both run with the fallback
- **WHEN** the run ends
- **THEN** the job summary names the fallback provider `codex` and the fallback model `gpt-6.2-astra`
- **AND** it names the step of the bump level request before the step of the release notes request as the requests run with the fallback

#### Scenario: Report a run with the fallback enabled but not used

- **GIVEN** a run that releases `0.1.1` with the fallback `codex` / `gpt-6.2-astra`, whose requests all succeed with the provider
- **WHEN** the run ends
- **THEN** the report names the fallback provider and the fallback model
- **AND** it names no request as run with the fallback

### Requirement: API keys stay in the environment

`release.sh` SHALL pass the credential of a provider to `lkai`, an API key or, for the provider `codex`, the Codex access token, only through the environment variable that `lkai` reads for the provider of that attempt. It SHALL NOT pass a credential as a command-line argument, and SHALL NOT write a credential or the whole environment to stdout, stderr, the job summary, a prompt file or the release notes.

#### Scenario: Inspect the lkai invocation

- **GIVEN** `LKAI_ANTHROPIC_API_KEY` is `sk-test-secret`
- **WHEN** `release.sh` runs a version bump with a test double of `lkai` that records its arguments
- **THEN** none of the recorded arguments contains `sk-test-secret`
- **AND** stdout, stderr, the job summary and the prompt files do not contain `sk-test-secret`

#### Scenario: Inspect the lkai invocation with the fallback

- **GIVEN** `LKAI_ANTHROPIC_API_KEY` is `sk-test-secret` and `LKAI_CODEX_ACCESS_TOKEN` is `codex-test-token`
- **AND** the fallback is `codex` / `gpt-6.2-astra` and `lkai` exits with status 1 for every request sent with the provider `anthropic`
- **WHEN** `release.sh` runs a version bump with a test double of `lkai` that records its arguments
- **THEN** none of the recorded arguments contains `sk-test-secret` or `codex-test-token`
- **AND** stdout, stderr, the job summary and the prompt files contain neither value

### Requirement: AI bump level answer

For a version bump, `release.sh` SHALL send one request through `lkai`, with the bump level prompt as a prompt file, first with the selected provider and model and then, when "Release fallback provider" calls for it, with the fallback provider and model. The prompt SHALL contain the previous version and the change data described in "Change data in prompts", and SHALL NOT contain a next version. It SHALL define the levels against the public interface, namely the public declarations of the `LKAIKit` library product, the command-line interface of `lkai` (its options, output and exit statuses), and the inputs and outputs of the setup action: `major` for a change that breaks the public interface, `minor` for a backward-compatible addition to it, and `patch` for every other change. It SHALL ask for exactly one of the three words. The answer SHALL be the standard output that is the result of the request, with leading and trailing spaces, tabs, CR and LF removed, and SHALL be accepted only when it is exactly `major`, `minor` or `patch`. Any other answer SHALL fail the run before any file is changed, with an error that contains at most the first 200 bytes of the answer, with an incomplete UTF-8 character at the end of those bytes removed, written as described in "AI text in the job log".

#### Scenario: Read the AI answer

- **GIVEN** a version bump whose `lkai` request exits with status 0 and the standard output listed
- **WHEN** `release.sh` reads the answer
- **THEN** the result is the one listed

##### Example: answers

| Standard output of `lkai` | Result |
| ------------------------- | ------ |
| `minor` followed by an LF | level `minor` |
| two spaces, `patch`, CR, LF | level `patch` |
| `Major` followed by an LF | rejected |
| `minor.` followed by an LF | rejected |
| `patch` LF `because the change only fixes a bug` LF | rejected |
| empty | rejected |

#### Scenario: Shorten a long rejected answer

- **GIVEN** an answer of 67 CJK characters of 3 bytes each in UTF-8
- **WHEN** `release.sh` rejects the answer
- **THEN** the error contains the first 66 characters of the answer and not the 67th
- **AND** stderr contains no message from the tool that removed the incomplete character

### Requirement: Release notes generation

For every plan that releases and for "Release repair", `release.sh` SHALL send one request through `lkai`, with the release notes prompt as a prompt file, first with the selected provider and model and then, when "Release fallback provider" calls for it, with the fallback provider and model. The prompt SHALL contain the version being released; the previous version or a statement that this is the first release; and the change data described in "Change data in prompts". It SHALL ask for release notes in Traditional Chinese, in Markdown, grouped under headings for breaking changes, new features, fixes and other changes, with groups that have no item left out. The release notes SHALL be the standard output that is the result of the request; when it is empty or consists only of whitespace, the run SHALL fail without changing any file, creating any commit or tag, pushing, or creating any release other than one that "Release repair" created earlier in the same run.

#### Scenario: Build the release notes prompt for a version bump

- **GIVEN** the previous version `0.1.0` and the next version `0.1.1`
- **WHEN** `release.sh` builds the release notes prompt
- **THEN** the prompt contains `0.1.1` and `0.1.0`

#### Scenario: Build the release notes prompt for the first release

- **GIVEN** no version tag exists and the current version is `0.1.0`
- **WHEN** `release.sh` builds the release notes prompt
- **THEN** the prompt contains `0.1.0` and says that this is the first release

#### Scenario: The release notes are blank

- **GIVEN** no version tag exists
- **AND** `lkai` exits with status 0 for the release notes request and writes only spaces and an LF
- **WHEN** `release.sh` reads the release notes
- **THEN** it exits with status 1
- **AND** no file is changed and no tag or release is created
