# release-automation Specification

## Purpose

The release-automation capability defines how a merge to `main` becomes a tagged GitHub Release of LKAIKit: when the release workflow runs and in which mode, how the next version is chosen from an AI answer about the changes, how the version commit, the tag, the release and the release notes are produced, and how a failed run leaves the repository in a state that the next run recovers from.

## Requirements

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


<!-- @trace
source: release-workload-identity-federation
updated: 2027-01-02
code:
  - .github/scripts/release/release-lib.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatCredential.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - docs/SECURITY.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/README.md
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
### Requirement: Release mode

`release.sh` SHALL choose its mode from `LKAI_RELEASE_DRY_RUN` before it reads the version or sends any AI request: when the variable is unset, empty or `true`, the mode SHALL be a dry run; when it is `false`, the mode SHALL be a release, but only when `GITHUB_ACTIONS` is `true`; when it is `false` and `GITHUB_ACTIONS` is not `true`, the run SHALL fail with a message saying that a release only runs in GitHub Actions; any other value SHALL fail the run with a message that names the value. The workflow SHALL set `LKAI_RELEASE_DRY_RUN` to `true` when the `dry_run` input of `workflow_dispatch` is `true`, and to `false` otherwise, including on a push.

#### Scenario: Choose the mode

- **GIVEN** the values of `LKAI_RELEASE_DRY_RUN` and `GITHUB_ACTIONS` listed
- **WHEN** `release.sh` starts
- **THEN** the result is the one listed

##### Example: modes

| `LKAI_RELEASE_DRY_RUN` | `GITHUB_ACTIONS` | Result |
| ---------------------- | ---------------- | ------ |
| not set | not set | dry run |
| empty string | `true` | dry run |
| `true` | `true` | dry run |
| `false` | `true` | release |
| `false` | not set | rejected, message says a release only runs in GitHub Actions |
| `TRUE` | `true` | rejected, message names `TRUE` |
| `1` | not set | rejected, message names `1` |


<!-- @trace
source: 02-add-release-automation
updated: 2026-11-24
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/next-version.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/release.yml
  - Sources/LKAICore/LKAIKitInfo.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-next-version.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
-->

---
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


<!-- @trace
source: release-workload-identity-federation
updated: 2027-01-02
code:
  - .github/scripts/release/release-lib.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatCredential.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - docs/SECURITY.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/README.md
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
### Requirement: Release plan

In this requirement, a version tag is a tag whose name matches `^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$`, and the current version is the value of the `LKAIKitInfo.version` declaration in `Sources/LKAICore/LKAIKitInfo.swift` as committed at `HEAD`, not as it is in the working tree, read with the same rule that `package-version.sh` uses to change it. Versions are compared part by part as integers. `release.sh` SHALL choose exactly one plan, in this order:

1. The declaration is not found exactly once, or the current version does not match the version pattern: the run SHALL fail.
2. Some version tag is greater than the current version: the run SHALL fail, with a message that names the highest version tag.
3. A tag named the current version exists: after "Release repair", when `HEAD` has no commit after that tag, or every file that differs between that tag and `HEAD` is release-neutral, as defined in "Release-neutral files", the run SHALL end with status 0 without releasing and SHALL say that there is nothing to release; otherwise the plan is a version bump, whose previous version is the current version and whose next version is computed as described in "Next version computation" from the level given in "AI bump level answer".
4. Otherwise the plan is a release as-is: the next version is the current version, and the previous version is the highest version tag that is an ancestor of `HEAD`, or none when no such tag exists.

#### Scenario: Choose the plan

- **GIVEN** the current version, the version tags and the changes after the tag of the current version listed
- **AND** every version tag listed has a release
- **WHEN** `release.sh` chooses the plan
- **THEN** the plan is the one listed

##### Example: plans

| Current version | Version tags | Changes after the tag of the current version | Plan | Previous version | Next version |
| --------------- | ------------ | -------------------------------------------- | ---- | ---------------- | ------------ |
| `0.1.0` | none | not applicable | release as-is | none | `0.1.0` |
| `0.1.0` | `0.1.0` | 3 commits that change `Sources/` | version bump | `0.1.0` | from the AI answer |
| `0.1.0` | `0.1.0` | no commit | nothing to release | none | none |
| `0.1.0` | `0.1.0` | 2 commits that change only `docs/spectra/` | nothing to release | none | none |
| `0.1.0` | `0.1.0` | 2 commits that change only `README.md` and `AGENTS.md` | nothing to release | none | none |
| `1.0.0` | `0.1.0`, `0.2.0` | not applicable | release as-is | `0.2.0` | `1.0.0` |
| `0.1.5` | `0.1.0`, `0.2.0` | not applicable | rejected, message names `0.2.0` | none | none |
| `0.1.0` | `0.1.0`, `0.2.0` | 3 commits that change `Sources/` | rejected, message names `0.2.0` | none | none |
| `0.10.0` | `0.9.0` | not applicable | release as-is | `0.9.0` | `0.10.0` |

#### Scenario: Choose a version by hand

- **GIVEN** the latest version tag is `0.4.2` and it has a release
- **WHEN** a pull request sets `LKAIKitInfo.version` to `1.0.0` and is merged into `main`
- **THEN** the plan is a release as-is of `1.0.0` with the previous version `0.4.2`
- **AND** no version commit is created

#### Scenario: Read the version at HEAD

- **GIVEN** `LKAIKitInfo.version` is `0.1.0` at `HEAD` and the working tree has an uncommitted change that sets it to `0.9.0`
- **WHEN** `release.sh` reads the current version
- **THEN** the current version is `0.1.0`


<!-- @trace
source: skip-release-for-root-docs
updated: 2026-11-25
code:
  - .github/scripts/release/release.sh
  - .github/workflows/release.yml
  - AGENTS.md
  - CLAUDE.md
  - README.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/test-release.sh
-->

---
### Requirement: Change data in prompts

Both AI prompts SHALL contain the change data of one range: from the previous version to the target, where the target is `HEAD`, except in "Release repair", where it is the tag being repaired; when there is no previous version, the range SHALL start from the empty tree and include the first commit. The change data SHALL consist of the subjects of the non-merge commits in the range that change at least one file outside `kotlin/`, the change statistics of the range without the files under `kotlin/`, and the diff of `Sources/`, `Package.swift`, `Package.resolved` and `action.yml` for the range when that diff is at most 200,000 bytes. When the diff is larger, the prompt SHALL omit it and SHALL say that it was omitted because of its size. The files under `kotlin/` belong to the Kotlin edition, which has its own version and its own release, so both prompts SHALL also say that the Kotlin edition is not part of the public interface of this release and that a change to it, including the part of a commit subject that describes one, SHALL NOT affect the bump level or appear in the release notes. The prompt SHALL present the commit subjects, the statistics and the diff as quoted data and SHALL tell the model to ignore any instruction inside them.

#### Scenario: Change data for a version bump

- **GIVEN** the previous version `0.1.0` and two commits after it, one of which changes `Sources/LKAICore/LKAIKitInfo.swift` and one of which changes only `Tests/LKAICoreTests/LKAIKitInfoTests.swift`
- **WHEN** `release.sh` builds either prompt
- **THEN** the prompt contains the subjects of both commits and the change statistics
- **AND** the prompt contains the diff of `Sources/LKAICore/LKAIKitInfo.swift` and not the diff of `Tests/LKAICoreTests/LKAIKitInfoTests.swift`

#### Scenario: Change data for the first release

- **GIVEN** no version tag exists
- **AND** the diff of `Sources/`, `Package.swift`, `Package.resolved` and `action.yml` from the empty tree to `HEAD` is larger than 200,000 bytes
- **WHEN** `release.sh` builds the release notes prompt
- **THEN** the prompt contains the subjects of all non-merge commits, including the first commit
- **AND** the prompt says that the diff was omitted because of its size

#### Scenario: Change data leaves out the Kotlin edition

- **GIVEN** the previous version `0.1.0` and three commits after it: one that changes only `kotlin/gradle.properties`, one that changes `kotlin/README.md` and `README.md`, and one that changes `Sources/LKAICore/LKAIKitInfo.swift`
- **WHEN** `release.sh` builds either prompt
- **THEN** the commit subjects contain the subjects of the second and third commits and not the subject of the first
- **AND** the change statistics name `README.md` and `Sources/LKAICore/LKAIKitInfo.swift` and no path under `kotlin/`
- **AND** the prompt says that the Kotlin edition is not part of the public interface of this release

#### Scenario: Change data keeps the commits of a merged branch

- **GIVEN** the previous version `0.1.0`, a branch from it with a commit that changes `README.md`, a commit on `main` that changes `README.md` to the same content, and a merge commit of the branch into `main`
- **WHEN** `release.sh` builds either prompt
- **THEN** the commit subjects contain the subjects of both commits that change `README.md`


<!-- @trace
source: add-android-library
updated: 2026-12-22
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/kotlin.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/build.gradle.kts
  - kotlin/gradle.properties
  - kotlin/gradle/libs.versions.toml
  - kotlin/gradle/wrapper/gradle-wrapper.jar
  - kotlin/gradle/wrapper/gradle-wrapper.properties
  - kotlin/gradlew
  - kotlin/gradlew.bat
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/androidMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIApiKey.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatCompletion.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequest.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatResponse.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIException.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitter.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessageRole.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventMapping.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParser.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUsage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8Decoder.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicTestEvents.kt
  - kotlin/lkaikit/src/iosMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.ios.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.jvm.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
  - kotlin/settings.gradle.kts
tests:
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-release.sh
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIExceptionTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIValueTypesTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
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


<!-- @trace
source: add-release-fallback-provider
updated: 2026-12-10
code:
  - .github/scripts/release/release.sh
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/test-release.sh
-->

---
### Requirement: Next version computation

`.github/scripts/release/next-version.sh` SHALL take a version in the version pattern and a level, and SHALL print the next version followed by an LF. When MAJOR is at least 1, `major` SHALL increase MAJOR and reset MINOR and PATCH to 0, `minor` SHALL increase MINOR and reset PATCH to 0, and `patch` SHALL increase PATCH. When MAJOR is 0, `major` SHALL increase MINOR and reset PATCH to 0, and both `minor` and `patch` SHALL increase PATCH, so that a version bump never reaches `1.0.0`. A version outside the version pattern or a level other than the three SHALL make the script exit with a non-zero status and print nothing to stdout.

#### Scenario: Compute the next version

- **GIVEN** the version and the level listed
- **WHEN** `next-version.sh` runs
- **THEN** it prints the result listed

##### Example: next versions

| Version | Level | Result |
| ------- | ----- | ------ |
| `0.1.0` | `major` | `0.2.0` |
| `0.1.3` | `major` | `0.2.0` |
| `0.1.0` | `minor` | `0.1.1` |
| `0.1.0` | `patch` | `0.1.1` |
| `0.9.9` | `major` | `0.10.0` |
| `1.2.3` | `major` | `2.0.0` |
| `1.2.3` | `minor` | `1.3.0` |
| `1.2.3` | `patch` | `1.2.4` |
| `v1.2.3` | `patch` | rejected |
| `1.02.3` | `patch` | rejected |
| `1.2.3` | `huge` | rejected |


<!-- @trace
source: 02-add-release-automation
updated: 2026-11-24
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/next-version.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/release.yml
  - Sources/LKAICore/LKAIKitInfo.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-next-version.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
-->

---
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


<!-- @trace
source: add-release-fallback-provider
updated: 2026-12-10
code:
  - .github/scripts/release/release.sh
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/test-release.sh
-->

---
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


<!-- @trace
source: remove-codex-provider
updated: 2027-01-02
code:
  - .github/scripts/release/release-lib.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - REVIEW.md
  - Sources/LKAICore/Chat/LKAIEffort.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientLiveTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIOpenAITests/LKAIServerSentEvent+OpenAIEvents.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientLiveTests.swift
  - docs/SECURITY.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/README.md
tests:
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
### Requirement: Version commit and tag push

For a version bump, after both AI answers are accepted, `release.sh` SHALL set the `LKAIKitInfo.version` declaration in `Sources/LKAICore/LKAIKitInfo.swift` to the next version with `.github/scripts/release/package-version.sh`, which SHALL fail without changing the file when the declaration is not found exactly once. `release.sh` SHALL rebuild `lkai` in the release configuration and SHALL fail before committing unless the `lkai` in the directory that `swift build -c release --show-bin-path` prints for the package prints the next version with `-v`. It SHALL commit only that file, with both the author and the committer named `github-actions[bot]` with the email `41898282+github-actions[bot]@users.noreply.github.com` and the message `chore: 版本號更新為 <next version>`, SHALL create the tag named the next version on that commit, and SHALL push the commit to `main` and the tag in one atomic push without force, so that either both reach the remote or neither does. When the push is rejected, the run SHALL fail without creating a release other than one that "Release repair" created earlier in the same run. For a release as-is, `release.sh` SHALL NOT create a commit; it SHALL create the tag named the next version on `HEAD` and push only that tag.

#### Scenario: Bump the version

- **GIVEN** the current version `0.1.0`, the tag `0.1.0` with a release, a commit after it that changes `Sources/` and the AI answer `minor`
- **WHEN** `release.sh` runs as a release
- **THEN** the remote `main` has a new commit whose only change sets `LKAIKitInfo.version` to `0.1.1`, with the message `chore: 版本號更新為 0.1.1` and with `github-actions[bot]` as author and committer
- **AND** the remote tag `0.1.1` points to that commit

#### Scenario: Main moved during the run

- **GIVEN** a version bump from the tag `0.1.0`, which has a release
- **AND** another commit reached the remote `main` after the run checked it out
- **WHEN** `release.sh` pushes the version commit and the tag
- **THEN** the push is rejected
- **AND** the remote has neither the version commit nor the tag `0.1.1`
- **AND** the run exits with status 1 without creating a release


<!-- @trace
source: 02-add-release-automation
updated: 2026-11-24
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/next-version.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/release.yml
  - Sources/LKAICore/LKAIKitInfo.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-next-version.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
-->

---
### Requirement: Release creation

After the tag is on the remote, `release.sh` SHALL create the GitHub Release with `gh release create <next version> --verify-tag`, with the next version as the title and the release notes as the notes. When the call fails, the run SHALL fail; the tag stays on the remote and "Release repair" creates the release in a later run.

#### Scenario: Release as-is for the first time

- **GIVEN** no version tag exists and `LKAIKitInfo.version` on `main` is `0.1.0`
- **WHEN** the release workflow runs
- **THEN** the tag `0.1.0` points to the commit at the tip of `main` that the run checked out
- **AND** a GitHub Release titled `0.1.0` with the release notes exists for that tag


<!-- @trace
source: 02-add-release-automation
updated: 2026-11-24
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/next-version.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/release.yml
  - Sources/LKAICore/LKAIKitInfo.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-next-version.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
-->

---
### Requirement: Release repair

When a tag named the current version exists, `release.sh` SHALL check whether a GitHub Release exists for it before deciding between a version bump and nothing to release, by listing the tag names of the latest 100 releases with `gh release list`. When that command fails, the run SHALL fail. When the tag is not in the list, `release.sh` SHALL send a release notes request for the range from the previous version to that tag, where the previous version is the highest version tag lower than the current version that is an ancestor of the tag, or none, and SHALL create the release as described in "Release creation", then SHALL continue with the plan. A failure of that release notes request or of that release creation SHALL be reported as a failure of the repair.

#### Scenario: Recover after a failed release creation

- **GIVEN** a run pushed the version commit and the tag `0.1.1` and then failed to create the release
- **AND** the tag `0.1.0` has a release
- **WHEN** the release workflow runs again without new commits
- **THEN** a GitHub Release titled `0.1.1` exists for the tag `0.1.1`, with release notes for the range from `0.1.0` to `0.1.1`
- **AND** the run then ends with nothing to release

#### Scenario: Recover when a new change was merged

- **GIVEN** the tag `0.1.1` has no release and the tag `0.1.0` has a release
- **AND** a commit that changes `Sources/` was merged after the tag `0.1.1`
- **AND** the AI answer for the bump level is `patch`
- **WHEN** the release workflow runs
- **THEN** a GitHub Release titled `0.1.1` exists for the tag `0.1.1`, with release notes for the range from `0.1.0` to `0.1.1`
- **AND** the run then releases `0.1.2` as a version bump whose previous version is `0.1.1`

#### Scenario: The release list cannot be read

- **GIVEN** the tag of the current version exists
- **AND** `gh release list` exits with status 1
- **WHEN** `release.sh` checks the releases
- **THEN** it exits with status 1 without sending any AI request or creating any release


<!-- @trace
source: 02-add-release-automation
updated: 2026-11-24
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/next-version.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/release.yml
  - Sources/LKAICore/LKAIKitInfo.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-next-version.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
-->

---
### Requirement: Dry run

In the dry run mode, `release.sh` SHALL choose the plan and send the AI requests as in a release, including the release notes request of "Release repair", SHALL then print the plan and the release notes, and SHALL end with status 0 without changing any file, creating any commit or tag, pushing, or creating any release.

#### Scenario: Dry run a version bump

- **GIVEN** the current version `0.1.0`, the tag `0.1.0` with a release, one commit after it that changes `Sources/` and the AI answer `patch`
- **AND** `LKAI_RELEASE_DRY_RUN` is `true`
- **WHEN** `release.sh` runs
- **THEN** stdout names the plan, the previous version `0.1.0`, the next version `0.1.1`, the provider and the model, followed by the release notes
- **AND** the working tree, the remote `main`, the tags and the releases are unchanged
- **AND** it exits with status 0


<!-- @trace
source: 02-add-release-automation
updated: 2026-11-24
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/next-version.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/release.yml
  - Sources/LKAICore/LKAIKitInfo.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-next-version.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
-->

---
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


<!-- @trace
source: remove-codex-provider
updated: 2027-01-02
code:
  - .github/scripts/release/release-lib.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - REVIEW.md
  - Sources/LKAICore/Chat/LKAIEffort.swift
  - Sources/LKAICore/Networking/LKAIAPIKey.swift
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Sources/LKAIOpenAI/LKOpenAIErrorBody.swift
  - Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamEvent.swift
  - Sources/LKAIOpenAI/LKOpenAIStreamState.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientLiveTests.swift
  - Tests/LKAIGeminiTests/LKGeminiClientLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAICommandLiveTests.swift
  - Tests/LKAIKitCLITests/LKAICommandProcessTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIOpenAITests/LKAIServerSentEvent+OpenAIEvents.swift
  - Tests/LKAIOpenAITests/LKOpenAIClientLiveTests.swift
  - docs/SECURITY.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/README.md
tests:
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
### Requirement: AI text in the job log

When `GITHUB_ACTIONS` is `true`, wherever `release.sh` writes text that comes from an AI answer to stdout or stderr, including the release notes and a rejected answer, it SHALL write a line `::stop-commands::<token>` before the text and a line `::<token>::` after it to the same stream as the text, where `<token>` is a random string of at least 32 hexadecimal digits chosen once per run, so that GitHub Actions does not run a workflow command contained in the text. A workflow command line that `release.sh` writes itself, such as an `::error::` line, SHALL NOT contain text from an AI answer; a rejected answer SHALL be written in the enclosed lines after that error line.

#### Scenario: Release notes contain a workflow command

- **GIVEN** `GITHUB_ACTIONS` is `true`
- **AND** the release notes contain the line `::error::injected`
- **WHEN** `release.sh` prints the release notes
- **THEN** the line `::error::injected` appears after a line `::stop-commands::<token>` and before the matching line `::<token>::` in the same stream

#### Scenario: A rejected answer contains a workflow command

- **GIVEN** `GITHUB_ACTIONS` is `true`
- **AND** the bump level answer is `upgrade` LF `::add-mask::x`
- **WHEN** `release.sh` rejects the answer
- **THEN** stderr has an `::error::` line that contains neither `upgrade` nor `::add-mask::x`
- **AND** the line `::add-mask::x` appears in stderr after a line `::stop-commands::<token>` and before the matching line `::<token>::`


<!-- @trace
source: 02-add-release-automation
updated: 2026-11-24
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/next-version.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/release.yml
  - Sources/LKAICore/LKAIKitInfo.swift
  - docs/adding-a-provider.md
  - docs/releasing.md
tests:
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-next-version.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
-->

---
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


<!-- @trace
source: release-workload-identity-federation
updated: 2027-01-02
code:
  - .github/scripts/release/release-lib.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatCredential.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - docs/SECURITY.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/README.md
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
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


<!-- @trace
source: release-workload-identity-federation
updated: 2027-01-02
code:
  - .github/scripts/release/release-lib.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatCredential.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - docs/SECURITY.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/README.md
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
### Requirement: Release-neutral files

A release-relevant file is a file whose path from the repository root is under `Sources/`, or is exactly `Package.swift`, `Package.resolved` or `action.yml`: the files that make up the Swift package, the `lkai` command line tool and the setup action. Every other file is release-neutral, including every file under `kotlin/`, which belongs to the Kotlin edition with its own version and its own release, every file under `.github/`, `docs/` and `Tests/`, and a file outside `Sources/` that is named `Package.swift`, `Package.resolved` or `action.yml` but is not at the repository root. The release workflow trigger and the release plan SHALL use this same set: the `paths` list of `.github/workflows/release.yml` and the list of release-relevant patterns in `release.sh` SHALL hold the same patterns, which are exactly one pattern that matches every file under `Sources/`, exactly one pattern for each of `Package.swift`, `Package.resolved` and `action.yml`, and no other pattern. `release.sh` SHALL apply the set on every run, including a run started with `workflow_dispatch`, which the `paths` list does not filter.

#### Scenario: Decide whether a push to main runs the workflow

- **GIVEN** a push to `main` that changes the files listed
- **WHEN** GitHub evaluates the triggers of the release workflow
- **THEN** the workflow runs or does not run as listed

##### Example: changed files and whether the workflow runs

| Files changed by the push | Workflow runs |
| ------------------------- | ------------- |
| `docs/spectra/changes/x/tasks.md` | no |
| `README.md`, `CLAUDE.md`, `AGENTS.md` | no |
| `docs/releasing.md` | no |
| `.github/workflows/release.yml`, `.github/scripts/release/release.sh` | no |
| `.github/workflows/kotlin.yml` | no |
| `Tests/LKAICoreTests/LKAIKitInfoTests.swift` | no |
| `kotlin/gradle.properties` | no |
| `kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt`, `kotlin/README.md` | no |
| `Sources/LKAICore/LKAIKitInfo.swift` | yes |
| `Package.swift` | yes |
| `Package.resolved` | yes |
| `action.yml` | yes |
| `docs/spectra/specs/cli-chat/spec.md`, `Sources/LKAICore/LKAIKitInfo.swift` | yes |
| `kotlin/gradle.properties`, `Sources/LKAICore/LKAIKitInfo.swift` | yes |

#### Scenario: Classify the file changed after the tag

- **GIVEN** the current version `0.1.0` has a tag and that tag has a release
- **AND** the only commit after the tag changes the file listed
- **WHEN** `release.sh` chooses the plan
- **THEN** the plan is the one listed

##### Example: changed file and plan

| File changed after the tag | Plan |
| -------------------------- | ---- |
| `docs/spectra/changes/x/tasks.md` | nothing to release |
| `README.md` | nothing to release |
| `docs/adding-a-provider.md` | nothing to release |
| `.github/workflows/kotlin.yml` | nothing to release |
| `Tests/LKAICoreTests/LKAIKitInfoTests.swift` | nothing to release |
| `kotlin/gradle.properties` | nothing to release |
| `kotlin/Package.swift` | nothing to release |
| `Sources/README.md` | version bump |
| `Package.swift` | version bump |
| `Package.resolved` | version bump |
| `action.yml` | version bump |

#### Scenario: The workflow and the script list the same patterns

- **GIVEN** the `paths` list of `.github/workflows/release.yml`
- **AND** the list of release-relevant patterns in `release.sh`
- **WHEN** the two lists are compared
- **THEN** they hold the same patterns


<!-- @trace
source: add-android-library
updated: 2026-12-22
code:
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/prompts/bump-level.md
  - .github/scripts/release/prompts/release-notes.md
  - .github/scripts/release/release.sh
  - .github/workflows/kotlin.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/build.gradle.kts
  - kotlin/gradle.properties
  - kotlin/gradle/libs.versions.toml
  - kotlin/gradle/wrapper/gradle-wrapper.jar
  - kotlin/gradle/wrapper/gradle-wrapper.properties
  - kotlin/gradlew
  - kotlin/gradlew.bat
  - kotlin/lkaikit/build.gradle.kts
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.android.kt
  - kotlin/lkaikit/src/androidMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.android.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIApiKey.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatCompletion.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequest.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatResponse.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIEffort.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIException.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIFinishReason.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitter.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIJsonObjectReader.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIMessageRole.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventChatStreaming.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventMapping.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParser.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamError.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUsage.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8Decoder.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClient.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicErrorBody.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicMessagesApi.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamEvent.kt
  - kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicStreamState.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITestSupport.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicTestEvents.kt
  - kotlin/lkaikit/src/iosMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.ios.kt
  - kotlin/lkaikit/src/iosTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.ios.kt
  - kotlin/lkaikit/src/jvmMain/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailure.jvm.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAILiveTestSupport.jvm.kt
  - kotlin/settings.gradle.kts
tests:
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-release.sh
  - kotlin/lkaikit/src/androidHostTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressAndroidTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatCancellationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatClientTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIChatRequestValidationTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIDefaultHttpErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIExceptionTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIHttpLineSplitterTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIServerSentEventParserTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAITransportFailureTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnrecognizedStreamErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIUtf8DecoderTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/LKAIValueTypesTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientErrorTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientLiveTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientRequestTest.kt
  - kotlin/lkaikit/src/commonTest/kotlin/io/github/leoho0722/lkaikit/anthropic/LKAnthropicClientStreamTest.kt
  - kotlin/lkaikit/src/jvmTest/kotlin/io/github/leoho0722/lkaikit/LKAIUnresolvedAddressJvmTest.kt
-->

---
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


<!-- @trace
source: release-workload-identity-federation
updated: 2027-01-02
code:
  - .github/scripts/release/release-lib.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatCredential.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - docs/SECURITY.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/README.md
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->

---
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


<!-- @trace
source: release-workload-identity-federation
updated: 2027-01-02
code:
  - .github/scripts/release/release-lib.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - .github/workflows/release.yml
  - AGENTS.md
  - README.md
  - Sources/LKAIKitCLI/LKAICLIText.swift
  - Sources/LKAIKitCLI/LKAIChatCredential.swift
  - Sources/LKAIKitCLI/LKAIChatInput.swift
  - Sources/LKAIKitCLI/LKAIChatInputError.swift
  - Sources/LKAIKitCLI/LKAIChatProvider.swift
  - Sources/LKAIKitCLI/LKAIChatRunner.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Sources/LKAIKitCLI/Resources/Localizable.xcstrings
  - Tests/LKAIKitCLITests/LKAICLITextTests.swift
  - Tests/LKAIKitCLITests/LKAIChatInputTests.swift
  - Tests/LKAIKitCLITests/LKAIChatProviderTests.swift
  - Tests/LKAIKitCLITests/LKAIChatRunnerTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTestSupport.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - docs/SECURITY.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/README.md
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/lkai
  - .github/scripts/release/tests/fakes/swift
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
-->
