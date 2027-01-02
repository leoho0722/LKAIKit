## MODIFIED Requirements

### Requirement: Release provider and model selection

`release.sh` SHALL read four environment variables: `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_MODEL`, the choice for this run, and `LKAI_RELEASE_DEFAULT_PROVIDER` and `LKAI_RELEASE_DEFAULT_MODEL`, the default of the repository. The provider SHALL be the first non-empty value of `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_DEFAULT_PROVIDER`, or `anthropic` when both are empty or unset. When `LKAI_RELEASE_PROVIDER` is not empty, the model SHALL be `LKAI_RELEASE_MODEL`; otherwise it SHALL be the first non-empty value of `LKAI_RELEASE_MODEL` and `LKAI_RELEASE_DEFAULT_MODEL`, or `claude-opus-5-5` when both are empty or unset and `LKAI_RELEASE_DEFAULT_PROVIDER` is also empty or unset. When no model results, the run SHALL fail before any AI request, with a message that names `LKAI_RELEASE_MODEL` and `LKAI_RELEASE_DEFAULT_MODEL`. `release.sh` SHALL NOT check the provider value or the presence of an API key itself; it SHALL pass the provider and the model to `lkai` unchanged, and a rejection by `lkai` is handled as described in "Release fallback provider" and "Failed AI request". The fallback provider and model are resolved in the same step, as described in "Release fallback provider". The workflow SHALL set `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_MODEL` to the `provider` and `model` inputs of `workflow_dispatch`, which are empty on a push, SHALL set `LKAI_RELEASE_DEFAULT_PROVIDER`, `LKAI_RELEASE_DEFAULT_MODEL`, `LKAI_RELEASE_FALLBACK_PROVIDER` and `LKAI_RELEASE_FALLBACK_MODEL` to the repository variables of the same names, and SHALL pass the repository secrets `LKAI_ANTHROPIC_API_KEY`, `LKAI_OPENAI_API_KEY` and `LKAI_GEMINI_API_KEY` to `release.sh` as environment variables of the same names.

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

#### Scenario: Map the fallback variables and the API keys

- **GIVEN** the repository variables `LKAI_RELEASE_FALLBACK_PROVIDER` set to `openai` and `LKAI_RELEASE_FALLBACK_MODEL` set to `gpt-6-luna`, and the repository secrets `LKAI_ANTHROPIC_API_KEY`, `LKAI_OPENAI_API_KEY` and `LKAI_GEMINI_API_KEY`, each with a different value
- **WHEN** the release workflow sets the environment of `release.sh`
- **THEN** `LKAI_RELEASE_FALLBACK_PROVIDER` is `openai` and `LKAI_RELEASE_FALLBACK_MODEL` is `gpt-6-luna`
- **AND** each of the three API key variables has the value of the secret of the same name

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
- **AND** the fallback is `openai` / `gpt-6-luna` and the provider and model are `anthropic` / `claude-opus-5-5`
- **AND** `lkai` exits with status 1 and writes `Error: credit balance is too low` for the bump level request sent with `anthropic`, and exits with status 64 and writes `Error: no API key is available` for the one sent with `openai`
- **WHEN** `release.sh` runs
- **THEN** it exits with status 1 and its stderr contains `Error: credit balance is too low` and `Error: no API key is available`
- **AND** the error message names `anthropic`, `claude-opus-5-5`, `openai` and `gpt-6-luna`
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

- **GIVEN** a run that releases `0.1.1` in GitHub Actions with the fallback `openai` / `gpt-6-luna`
- **AND** the bump level request and the release notes request were both run with the fallback
- **WHEN** the run ends
- **THEN** the job summary names the fallback provider `openai` and the fallback model `gpt-6-luna`
- **AND** it names the step of the bump level request before the step of the release notes request as the requests run with the fallback

#### Scenario: Report a run with the fallback enabled but not used

- **GIVEN** a run that releases `0.1.1` with the fallback `openai` / `gpt-6-luna`, whose requests all succeed with the provider
- **WHEN** the run ends
- **THEN** the report names the fallback provider and the fallback model
- **AND** it names no request as run with the fallback

### Requirement: API keys stay in the environment

`release.sh` SHALL pass the API key of a provider to `lkai` only through the environment variable that `lkai` reads for the provider of that attempt. It SHALL NOT pass an API key as a command-line argument, and SHALL NOT write an API key or the whole environment to stdout, stderr, the job summary, a prompt file or the release notes.

#### Scenario: Inspect the lkai invocation

- **GIVEN** `LKAI_ANTHROPIC_API_KEY` is `sk-test-secret`
- **WHEN** `release.sh` runs a version bump with a test double of `lkai` that records its arguments
- **THEN** none of the recorded arguments contains `sk-test-secret`
- **AND** stdout, stderr, the job summary and the prompt files do not contain `sk-test-secret`

#### Scenario: Inspect the lkai invocation with the fallback

- **GIVEN** `LKAI_ANTHROPIC_API_KEY` is `sk-test-secret` and `LKAI_OPENAI_API_KEY` is `sk-fallback-secret`
- **AND** the fallback is `openai` / `gpt-6-luna` and `lkai` exits with status 1 for every request sent with the provider `anthropic`
- **WHEN** `release.sh` runs a version bump with a test double of `lkai` that records its arguments
- **THEN** none of the recorded arguments contains `sk-test-secret` or `sk-fallback-secret`
- **AND** stdout, stderr, the job summary and the prompt files contain neither value

### Requirement: Release script test isolation

The tests in `.github/scripts/release/tests/`, run by `.github/scripts/release/tests/run-tests.sh`, SHALL replace `lkai`, `gh`, `swift`, `curl` and the Gradle wrapper of the Kotlin project with test doubles and SHALL use temporary git repositories whose git configuration does not depend on the global or system git configuration of the machine. Before each test, `run-tests.sh` SHALL unset `GITHUB_ACTIONS`, `GITHUB_STEP_SUMMARY`, `GITHUB_OUTPUT`, `GH_REPO`, `GH_TOKEN`, every variable whose name starts with `LKAI_RELEASE_`, every variable whose name starts with `ORG_GRADLE_PROJECT_`, and every variable whose name starts with `LKAI_` and ends with `_API_KEY`, so that a test sets each of them itself and the results are the same inside and outside GitHub Actions. The tests SHALL capture the output of the scripts under test, so that no line of it reaches the job log as a workflow command. They send no AI request, change no GitHub repository, do not contact Maven Central and do not build the package or the Kotlin library. `run-tests.sh` SHALL exit with status 0 when every test passes and with a non-zero status otherwise; the CI job that runs it is described in continuous-integration "Release script tests in CI".

#### Scenario: Run the tests inside GitHub Actions

- **GIVEN** `GITHUB_ACTIONS` is `true` and `GITHUB_STEP_SUMMARY` names a file
- **WHEN** `run-tests.sh` runs
- **THEN** every test has the same result as when neither variable is set
- **AND** the file named by `GITHUB_STEP_SUMMARY` is unchanged
- **AND** no line of the output of `run-tests.sh` starts with `::`

#### Scenario: Clear the provider credentials before each test

- **GIVEN** `LKAI_OPENAI_API_KEY` and `ORG_GRADLE_PROJECT_signingInMemoryKey` are both set to `stale-value` in the shell that runs `run-tests.sh`
- **WHEN** a test function runs
- **THEN** neither variable is set inside that test function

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
| `openai` | `gpt-6-luna` | `anthropic` / `claude-opus-5-5` | `openai` / `gpt-6-luna` |
| `anthropic` | `claude-sonnet-5-5` | `anthropic` / `claude-opus-5-5` | `anthropic` / `claude-sonnet-5-5` |
| `openai` | `gpt-6-luna` | `openai` / `gpt-6-luna` | none, one warning line |
| `openai` | not set | `anthropic` / `claude-opus-5-5` | rejected before any AI request, message names both variables |
| empty string | `gpt-6-luna` | `anthropic` / `claude-opus-5-5` | rejected before any AI request, message names both variables |

#### Scenario: The provider has no credit and the fallback answers

- **GIVEN** a version bump from the tag `0.1.0`, which has a release
- **AND** the fallback is `openai` / `gpt-6-luna` and the provider and model are `anthropic` / `claude-opus-5-5`
- **AND** `lkai` exits with status 1 and writes `Error: credit balance is too low` to stderr for every request sent with the provider `anthropic`, and answers `patch` and the release notes for the provider `openai`
- **WHEN** `release.sh` runs as a release
- **THEN** the bump level request and the release notes request are each run twice, first with `anthropic` / `claude-opus-5-5` and then with `openai` / `gpt-6-luna`, with the same prompt and the same other options
- **AND** stderr has two warning lines, each written after the stderr of the attempt that it names and before the second attempt
- **AND** the tag `0.1.1` is pushed and its release contains the release notes that the fallback wrote

#### Scenario: A missing key of the provider also uses the fallback

- **GIVEN** the fallback is `openai` / `gpt-6-luna`
- **AND** `lkai` exits with status 64 for every request sent with the provider `anthropic`
- **WHEN** `release.sh` runs a dry run of a version bump
- **THEN** each request is run again with `openai` / `gpt-6-luna`
- **AND** `release.sh` exits with status 0 when the fallback answers

#### Scenario: Another failure status also uses the fallback

- **GIVEN** the fallback is `openai` / `gpt-6-luna`
- **AND** `lkai` exits with status 70, a status that `lkai` does not document, for every request sent with the provider `anthropic`, and answers for the provider `openai`
- **WHEN** `release.sh` runs a dry run of a version bump
- **THEN** each request is run again with `openai` / `gpt-6-luna`
- **AND** `release.sh` exits with status 0

#### Scenario: An incomplete answer does not use the fallback

- **GIVEN** a version bump from the tag `0.1.0`, which has a release
- **AND** the fallback is `openai` / `gpt-6-luna`
- **AND** `lkai` exits with status 2 for the release notes request sent with the provider `anthropic`
- **WHEN** `release.sh` runs
- **THEN** the release notes request is run once, with the provider `anthropic`
- **AND** stderr has no warning line about the fallback
- **AND** `release.sh` exits with status 1 as described in "Failed AI request"

#### Scenario: The repair request uses the fallback

- **GIVEN** the tag `0.1.1` has no release and no commit was made after it
- **AND** the fallback is `openai` / `gpt-6-luna`
- **AND** `lkai` exits with status 1 for every request sent with the provider `anthropic` and answers for the provider `openai`
- **WHEN** `release.sh` runs as a release
- **THEN** the release notes request of "Release repair" is run with `anthropic` and then with `openai`
- **AND** a release exists for the tag `0.1.1` with the release notes that the fallback wrote

#### Scenario: A fallback model with a workflow command stays on one line

- **GIVEN** `GITHUB_ACTIONS` is `true`
- **AND** `LKAI_RELEASE_FALLBACK_PROVIDER` is `openai` and `LKAI_RELEASE_FALLBACK_MODEL` is `m` LF `::error::x`
- **AND** `lkai` exits with status 1 for the first request sent with the provider `anthropic`
- **WHEN** `release.sh` writes the warning line and the report
- **THEN** no line of stdout or stderr is `::error::x`
- **AND** `lkai` receives the fallback model `m` LF `::error::x` unchanged
