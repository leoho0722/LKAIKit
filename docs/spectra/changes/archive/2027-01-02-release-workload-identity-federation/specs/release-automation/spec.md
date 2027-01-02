## MODIFIED Requirements

### Requirement: Release workflow trigger

The repository SHALL provide a GitHub Actions workflow at `.github/workflows/release.yml` that runs on a push to `main`, except when every file changed by the push is release-neutral, as defined in "Release-neutral files", which also lists examples of pushes that run or do not run the workflow. The workflow SHALL also run on `workflow_dispatch` with three inputs: `provider` and `model`, strings that default to empty, and `dry_run`, a boolean that defaults to `false`. Its job SHALL run on the GitHub-hosted runner labeled `xcode-27`, SHALL be granted only the `contents: write` and `id-token: write` permissions, the second one so that it can request the GitHub OIDC token of "Anthropic access token exchange", and SHALL stop after 30 minutes. Runs that can release SHALL share one concurrency group in which at most one run executes at a time and a newer run SHALL NOT cancel a run in progress; dry runs SHALL use a separate concurrency group, so that a dry run never replaces a waiting run that can release. The job SHALL check out the tip of `main` at the time the job starts, with the full history and all tags and with the credentials that the checkout stores kept for later pushes, rather than the commit that triggered the run; it SHALL then use the setup action with `uses: ./` and run `.github/scripts/release/release.sh`.

#### Scenario: A push by the release workflow itself

- **GIVEN** the release workflow pushed a version commit and a tag with the repository's `GITHUB_TOKEN`
- **WHEN** GitHub evaluates the triggers of the release workflow
- **THEN** no new run of the workflow starts

#### Scenario: Two pushes in quick succession

- **GIVEN** a run of the release workflow is in progress
- **WHEN** another push to `main` triggers the workflow
- **THEN** the new run waits until the run in progress ends
- **AND** the new run checks out the tip of `main` at the time its job starts

#### Scenario: A dry run while a release run waits

- **GIVEN** a release run is in progress and another release run is waiting
- **WHEN** the owner starts a dry run with `workflow_dispatch`
- **THEN** the waiting release run is not cancelled

### Requirement: Release provider and model selection

`release.sh` SHALL read four environment variables: `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_MODEL`, the choice for this run, and `LKAI_RELEASE_DEFAULT_PROVIDER` and `LKAI_RELEASE_DEFAULT_MODEL`, the default of the repository. The provider SHALL be the first non-empty value of `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_DEFAULT_PROVIDER`, or `anthropic` when both are empty or unset. When `LKAI_RELEASE_PROVIDER` is not empty, the model SHALL be `LKAI_RELEASE_MODEL`; otherwise it SHALL be the first non-empty value of `LKAI_RELEASE_MODEL` and `LKAI_RELEASE_DEFAULT_MODEL`, or `claude-opus-5-5` when both are empty or unset and `LKAI_RELEASE_DEFAULT_PROVIDER` is also empty or unset. When no model results, the run SHALL fail before any AI request, with a message that names `LKAI_RELEASE_MODEL` and `LKAI_RELEASE_DEFAULT_MODEL`. Apart from the check of "Anthropic access token exchange", `release.sh` SHALL NOT check the provider value or the presence of a credential itself; it SHALL pass the provider and the model to `lkai` unchanged, and a rejection by `lkai` is handled as described in "Release fallback provider" and "Failed AI request". The fallback provider and model are resolved in the same step, as described in "Release fallback provider". The workflow SHALL set `LKAI_RELEASE_PROVIDER` and `LKAI_RELEASE_MODEL` to the `provider` and `model` inputs of `workflow_dispatch`, which are empty on a push, SHALL set `LKAI_RELEASE_DEFAULT_PROVIDER`, `LKAI_RELEASE_DEFAULT_MODEL`, `LKAI_RELEASE_FALLBACK_PROVIDER` and `LKAI_RELEASE_FALLBACK_MODEL` to the repository variables of the same names, and SHALL pass the repository secrets `ANTHROPIC_FEDERATION_RULE_ID`, `ANTHROPIC_ORGANIZATION_ID`, `LKAI_OPENAI_API_KEY` and `LKAI_GEMINI_API_KEY` to `release.sh` as environment variables of the same names, in that step only. The workflow SHALL NOT refer to an API key of Anthropic.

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

#### Scenario: Map the fallback variables and the credentials

- **GIVEN** the repository variables `LKAI_RELEASE_FALLBACK_PROVIDER` set to `openai` and `LKAI_RELEASE_FALLBACK_MODEL` set to `gpt-6-luna`, and the repository secrets `ANTHROPIC_FEDERATION_RULE_ID`, `ANTHROPIC_ORGANIZATION_ID`, `LKAI_OPENAI_API_KEY` and `LKAI_GEMINI_API_KEY`, each with a different value
- **WHEN** the release workflow sets the environment of `release.sh`
- **THEN** `LKAI_RELEASE_FALLBACK_PROVIDER` is `openai` and `LKAI_RELEASE_FALLBACK_MODEL` is `gpt-6-luna`
- **AND** each of the four variables has the value of the secret of the same name

#### Scenario: lkai rejects the provider

- **GIVEN** `LKAI_RELEASE_PROVIDER` is `gemini` and `LKAI_RELEASE_MODEL` is `x`
- **AND** the fallback is not enabled
- **WHEN** `release.sh` sends its first AI request
- **THEN** `lkai` exits with status 64
- **AND** `release.sh` exits with status 1 as described in "Failed AI request"

### Requirement: API keys stay in the environment

`release.sh` SHALL pass the API key or the access token of a provider to `lkai` only through the environment variable that `lkai` reads for the provider of that attempt. It SHALL NOT pass an API key, a GitHub OIDC token, the GitHub token that requests it, or an Anthropic access token as a command-line argument of any command, and SHALL NOT write any of them or the whole environment to stdout, stderr, the job summary, a job output, a prompt file, the release notes or any other file. The only exception is the `::add-mask::` command of "Anthropic access token exchange", which the GitHub runner consumes.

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

#### Scenario: Inspect the commands of a release with an Anthropic access token

- **GIVEN** `release.sh` runs a version bump as a release in GitHub Actions with the provider `anthropic`
- **WHEN** the arguments of every command, stdout, stderr, the job summary and the prompt files are inspected
- **THEN** apart from the `::add-mask::` lines, none of them contains a GitHub OIDC token, the GitHub token that requests it or an Anthropic access token
- **AND** the access token is in the environment of `lkai` and not in that of `curl`, `gh` or `swift`
- **AND** the GitHub token that requests the OIDC token is not in the environment of any of these commands

### Requirement: Release script test isolation

The tests in `.github/scripts/release/tests/`, run by `.github/scripts/release/tests/run-tests.sh`, SHALL replace `lkai`, `gh`, `swift`, `curl` and the Gradle wrapper of the Kotlin project with test doubles and SHALL use temporary git repositories whose git configuration does not depend on the global or system git configuration of the machine. Before each test, `run-tests.sh` SHALL unset `GITHUB_ACTIONS`, `GITHUB_STEP_SUMMARY`, `GITHUB_OUTPUT`, `GH_REPO`, `GH_TOKEN`, every variable whose name starts with `LKAI_RELEASE_`, every variable whose name starts with `ORG_GRADLE_PROJECT_`, every variable whose name starts with `LKAI_` and ends with `_API_KEY` or `_ACCESS_TOKEN`, every variable whose name starts with `ANTHROPIC_`, and every variable whose name starts with `ACTIONS_ID_TOKEN_REQUEST_`, so that a test sets each of them itself and the results are the same inside and outside GitHub Actions. The tests SHALL capture the output of the scripts under test, so that no line of it reaches the job log as a workflow command. They send no AI request, change no GitHub repository, do not contact Maven Central, GitHub's OIDC endpoint or Anthropic's token endpoint and do not build the package or the Kotlin library. `run-tests.sh` SHALL exit with status 0 when every test passes and with a non-zero status otherwise; the CI job that runs it is described in continuous-integration "Release script tests in CI".

#### Scenario: Run the tests inside GitHub Actions

- **GIVEN** `GITHUB_ACTIONS` is `true` and `GITHUB_STEP_SUMMARY` names a file
- **WHEN** `run-tests.sh` runs
- **THEN** every test has the same result as when neither variable is set
- **AND** the file named by `GITHUB_STEP_SUMMARY` is unchanged
- **AND** no line of the output of `run-tests.sh` starts with `::`

#### Scenario: Clear the provider credentials before each test

- **GIVEN** `LKAI_OPENAI_API_KEY`, `LKAI_ANTHROPIC_ACCESS_TOKEN`, `ANTHROPIC_FEDERATION_RULE_ID`, `ACTIONS_ID_TOKEN_REQUEST_TOKEN` and `ORG_GRADLE_PROJECT_signingInMemoryKey` are all set to `stale-value` in the shell that runs `run-tests.sh`
- **WHEN** a test function runs
- **THEN** none of these variables is set inside that test function

### Requirement: Release fallback provider

`release.sh` SHALL read the environment variables `LKAI_RELEASE_FALLBACK_PROVIDER` and `LKAI_RELEASE_FALLBACK_MODEL` in the step that resolves the provider and the model, before any AI request. When both are empty or unset, the run SHALL have no fallback and SHALL behave as it does when neither variable exists. When exactly one of them is empty or unset, the run SHALL fail in that step before any AI request, with a message that names `LKAI_RELEASE_FALLBACK_PROVIDER` and `LKAI_RELEASE_FALLBACK_MODEL`. When both are non-empty and equal the resolved provider and model, the run SHALL have no fallback and SHALL write one warning line that says that the fallback is not used in this run. Otherwise the fallback SHALL be enabled with these two values, which `release.sh` SHALL pass to `lkai` unchanged without checking them.

When the fallback is enabled and `lkai` exits with a status other than 0 and 2 for a request sent with the provider and the model, whether it is the release notes request of "Release repair", the bump level request or the release notes request, `release.sh` SHALL write the stderr of that attempt as it writes the stderr of any request, SHALL then write one warning line that names the step, the provider, the model, the exit status, the fallback provider and the fallback model, and SHALL then run `lkai` once more with the fallback provider and the fallback model, the same prompt file and the same other options. The exit status and the stdout of that second attempt SHALL be the result of the request, and its stderr SHALL be written after the warning line in the same way as the stderr of the first attempt. `release.sh` SHALL NOT run a third attempt for the same request. A failure described in "Anthropic access token exchange" happens before `lkai` runs and SHALL stop the run without using the fallback. When `lkai` exits with status 0 or 2 for the provider and the model, `release.sh` SHALL NOT run the request with the fallback. Every request SHALL be sent first with the provider and the model, whatever happened to an earlier request of the same run. A warning line SHALL start with `::warning::` when `GITHUB_ACTIONS` is `true` and with `Warning: ` otherwise, and SHALL show every CR and LF of the values it contains as visible text, so that it stays one line. The dry run mode and the release mode SHALL use the fallback in the same way.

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

## ADDED Requirements

### Requirement: Anthropic access token exchange

When `GITHUB_ACTIONS` is `true` and the resolved provider or the enabled fallback provider is `anthropic`, `release.sh` SHALL authenticate to Anthropic with Workload Identity Federation instead of an API key. In the step that resolves the provider and the model, before any request, it SHALL fail when any of `ANTHROPIC_FEDERATION_RULE_ID`, `ANTHROPIC_ORGANIZATION_ID`, `ACTIONS_ID_TOKEN_REQUEST_URL` and `ACTIONS_ID_TOKEN_REQUEST_TOKEN` is empty or unset, with a message that names every missing one, and when one of the two identifiers holds a character other than ASCII letters, digits, `_` and `-`, with a message that names it and not its value. Otherwise, including outside GitHub Actions, `release.sh` SHALL NOT request any token, and `lkai` reads its credential itself.

Immediately before every `lkai` attempt with the provider `anthropic`, including an attempt with the fallback, `release.sh` SHALL request a new GitHub OIDC token for the audience `https://api.anthropic.com`, SHALL exchange it once at `https://api.anthropic.com/v1/oauth/token`, and SHALL pass the resulting access token in `LKAI_ANTHROPIC_ACCESS_TOKEN` to that attempt only. It SHALL NOT use a GitHub OIDC token or an access token twice, and SHALL NOT retry an exchange, because a GitHub OIDC token can be exchanged only once. It SHALL register each of the two tokens with `::add-mask::`, outside the protected AI text, before any other use of it.

When the OIDC token cannot be obtained, the exchange fails, or its response has no usable access token, the run SHALL fail at that point with status 1, without running `lkai` for that attempt and without using the fallback, in the state described in "Failed AI request". For status 401 the message SHALL point to the authentication history in the Claude Console, which is the only place that shows the reason. For any other status than 200 the message SHALL name the status, and the response SHALL be written as AI text.

Only the `release` job of the release workflow and the `prepare` job of the Kotlin release workflow SHALL be granted `id-token: write`.

#### Scenario: Exchange a token for each attempt

- **GIVEN** a version bump as a release in GitHub Actions with the provider `anthropic`
- **WHEN** `release.sh` runs
- **THEN** it requests two GitHub OIDC tokens and makes two exchanges, each immediately before one of the two `lkai` runs
- **AND** each exchange sends a different OIDC token with the two identifiers
- **AND** each `lkai` run receives the access token of its own exchange

#### Scenario: An identifier is missing

- **GIVEN** `GITHUB_ACTIONS` is `true`, the provider is `anthropic`, and the variables listed are not set
- **WHEN** `release.sh` runs
- **THEN** it exits with status 1 in the step that resolves the provider and the model, and its message names every variable listed
- **AND** neither `curl` nor `lkai` runs

##### Example: missing variables

| Not set |
| ------- |
| `ANTHROPIC_FEDERATION_RULE_ID` |
| `ANTHROPIC_ORGANIZATION_ID` |
| `ACTIONS_ID_TOKEN_REQUEST_URL`, `ACTIONS_ID_TOKEN_REQUEST_TOKEN` |
| `ANTHROPIC_FEDERATION_RULE_ID`, `ANTHROPIC_ORGANIZATION_ID` |

#### Scenario: The exchange fails

- **GIVEN** a version bump as a release in GitHub Actions with the provider `anthropic` and the fallback `openai` / `gpt-6-luna`
- **AND** the exchange has the result listed
- **WHEN** `release.sh` runs
- **THEN** it exits with status 1 and its message contains the text listed
- **AND** `lkai` does not run, the exchange is made once, and no commit, tag or release is created

##### Example: failed exchanges

| Result | Text in the message |
| ------ | ------------------- |
| GitHub does not return an OIDC token | `id-token: write` |
| status 401 | `authentication history` |
| status 400 | `400` |
| no connection | `curl` |
| status 200 without an access token | `access_token` |

#### Scenario: Only the fallback is Anthropic

- **GIVEN** GitHub Actions, the provider `openai`, and the fallback `anthropic` / `claude-opus-5-5`
- **AND** `lkai` exits with status 1 for every request sent with the provider `openai`
- **WHEN** `release.sh` runs a version bump
- **THEN** no exchange is made before the attempts with `openai`, and one is made before each attempt with `anthropic`

#### Scenario: No exchange is needed

- **GIVEN** the situation listed
- **WHEN** `release.sh` runs a version bump without the two identifiers
- **THEN** it requests no token and the requests are sent

##### Example: situations without an exchange

| `GITHUB_ACTIONS` | Provider | Fallback |
| ---------------- | -------- | -------- |
| not set | `anthropic` | none |
| `true` | `openai` | none |

#### Scenario: Only the two release jobs can request an OIDC token

- **GIVEN** the workflows in `.github/workflows/`
- **WHEN** their permissions are listed
- **THEN** `id-token: write` appears once in the `release` job of `release.yml`, once in the `prepare` job of `kotlin-release.yml`, and nowhere else
- **AND** no workflow refers to `LKAI_ANTHROPIC_API_KEY`
