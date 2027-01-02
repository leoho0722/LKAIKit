# kotlin-release-automation Specification

## Purpose

The kotlin-release-automation capability defines how a merge to `main` becomes a published version of the Kotlin edition of LKAIKit: when the Kotlin release workflow runs, how the next version and its release notes are chosen, how a merge publishes without a manual step, how the version commit, the `kmp-` tag, the Maven Central version and the GitHub Release are produced, and how a failed publication is resumed, all without changing any version, tag or release of the Swift package.

## Requirements

### Requirement: Kotlin release workflow

The repository SHALL provide a GitHub Actions workflow at `.github/workflows/kotlin-release.yml` that runs on a push to `main` that changes at least one Kotlin release-relevant file, as defined in "Kotlin release-relevant files", and on `workflow_dispatch` with the inputs `provider` and `model`, strings that default to empty, and `dry_run`, a boolean that defaults to `false`. The workflow SHALL have exactly two jobs, both on the GitHub-hosted runner labeled `xcode-27`:

1. `prepare` SHALL be granted only the `contents: read` and `id-token: write` permissions, SHALL obtain the credential of Anthropic as described in release-automation "Anthropic access token exchange" and not from an API key, SHALL check out the tip of `main` at the time the job starts with the full history and all tags, SHALL use the setup action with `uses: ./`, and SHALL run `.github/scripts/release/kotlin-release.sh prepare`.
2. `publish` SHALL depend on `prepare`, SHALL run only when `prepare` reports that there is a version to publish and then without waiting for anyone, SHALL use the environment `maven-central`, SHALL be granted only the `contents: write` and `actions: write` permissions, SHALL check out the tip of `main` at the time the job starts with the full history, all tags and the stored credentials, SHALL install JDK 17 and validate the Gradle wrapper, SHALL run `.github/scripts/release/kotlin-release.sh publish`, and SHALL stop after 90 minutes.

Runs that can publish SHALL share one concurrency group for the whole workflow, in which a newer run waits for the run in progress and does not cancel it; dry runs SHALL use a separate group. The workflow SHALL NOT use a concurrency group of the Swift release workflow. Third-party actions SHALL be pinned to full commit SHAs, and values from the `inputs`, `vars`, `secrets`, `needs` and `github` contexts SHALL reach the scripts only through `env`.

#### Scenario: Nothing to publish skips the publish job

- **GIVEN** a run whose `prepare` job reports that there is nothing to publish
- **WHEN** GitHub evaluates the `publish` job
- **THEN** the `publish` job is skipped and the run succeeds

#### Scenario: A dry run never reaches the publish job

- **GIVEN** a change to a Kotlin release-relevant file after the tag of the current version
- **WHEN** the owner starts the workflow with `dry_run` set to `true`
- **THEN** `prepare` prints the plan, the next version and the release notes
- **AND** the `publish` job is skipped

#### Scenario: A merge publishes without a manual step

- **GIVEN** a merge to `main` that changes a Kotlin release-relevant file
- **WHEN** the `prepare` job reports a version to publish
- **THEN** the `publish` job starts in the same run without an approval

#### Scenario: A push by the Kotlin release workflow itself

- **GIVEN** the `publish` job pushed a version commit and a tag with the repository's `GITHUB_TOKEN`
- **WHEN** GitHub evaluates the triggers of the Swift and the Kotlin release workflows
- **THEN** no new run of either workflow starts

#### Scenario: The Kotlin preparation exchanges a token for each attempt

- **GIVEN** a `version-bump` in GitHub Actions with the provider `anthropic`
- **WHEN** `kotlin-release.sh prepare` runs
- **THEN** it makes one exchange before each of its two `lkai` runs
- **AND** neither its stdout, nor its stderr apart from the `::add-mask::` lines, nor a job output contains a token

#### Scenario: The Kotlin preparation cannot exchange a token

- **GIVEN** a `version-bump` in GitHub Actions with the provider `anthropic`, and the exchange answers with status 401
- **WHEN** `kotlin-release.sh prepare` runs
- **THEN** it exits with status 1 without running `lkai` and without writing a job output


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
### Requirement: Kotlin release-relevant files

A Kotlin release-relevant file is a file under `kotlin/lkaikit/src/commonMain/`, `kotlin/lkaikit/src/androidMain/`, `kotlin/lkaikit/src/iosMain/` or `kotlin/lkaikit/src/jvmMain/`, or exactly one of `kotlin/lkaikit/build.gradle.kts`, `kotlin/build.gradle.kts`, `kotlin/settings.gradle.kts`, `kotlin/gradle.properties` and `kotlin/gradle/libs.versions.toml`: the files that decide what is published. Every other file is not, including the tests, `kotlin/README.md`, `kotlin/CHANGELOG.md`, the Gradle wrapper and every file outside `kotlin/`. The `paths` list of `.github/workflows/kotlin-release.yml` and the list of Kotlin release-relevant patterns in `kotlin-release.sh` SHALL hold the same patterns in the same order, and every directory in `kotlin/lkaikit/src/` whose name ends with `Main` SHALL be covered by one of them. `kotlin-release.sh` SHALL apply the list on every run, including a run started with `workflow_dispatch`.

#### Scenario: Classify the file changed after the Kotlin tag

- **GIVEN** the current Kotlin version `0.1.0` has the tag `kmp-0.1.0` and that tag has a release
- **AND** the only commit after the tag changes the file listed
- **WHEN** `kotlin-release.sh prepare` chooses the plan
- **THEN** the plan is the one listed

##### Example: changed file and Kotlin plan

| File changed after the tag | Plan |
| -------------------------- | ---- |
| `kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt` | version bump |
| `kotlin/lkaikit/src/iosMain/kotlin/Added.kt` | version bump |
| `kotlin/lkaikit/build.gradle.kts` | version bump |
| `kotlin/gradle/libs.versions.toml` | version bump |
| `kotlin/lkaikit/src/commonTest/kotlin/AddedTest.kt` | nothing to release |
| `kotlin/README.md` | nothing to release |
| `kotlin/CHANGELOG.md` | nothing to release |
| `kotlin/gradle/wrapper/gradle-wrapper.properties` | nothing to release |
| `Sources/LKAICore/LKAIKitInfo.swift` | nothing to release |

#### Scenario: The Kotlin workflow and script list the same patterns

- **GIVEN** the `paths` list of `.github/workflows/kotlin-release.yml` and the list of patterns in `kotlin-release.sh`
- **WHEN** the two lists are compared
- **THEN** they hold the same patterns in the same order

#### Scenario: A new main source set is covered

- **GIVEN** the directories in `kotlin/lkaikit/src/` whose names end with `Main`
- **WHEN** each of them is compared with the list of patterns
- **THEN** each one has a pattern that matches every file under it


<!-- @trace
source: automate-kotlin-release
updated: 2026-12-23
code:
  - .github/scripts/release/changelog.sh
  - .github/scripts/release/kotlin-release.sh
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/kotlin-bump-level.md
  - .github/scripts/release/prompts/kotlin-release-notes.md
  - .github/scripts/release/release-lib.sh
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/gradlew
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-changelog.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
  - .github/scripts/release/tests/test-script-style.sh
-->

---
### Requirement: Kotlin release plan

In this requirement, a Kotlin version tag is a tag named `kmp-<version>` whose version has the form `MAJOR.MINOR.PATCH`, and the current Kotlin version is the value of `VERSION_NAME` in `kotlin/gradle.properties` as committed at `HEAD`, not as it is in the working tree. `kotlin-release.sh prepare` SHALL choose exactly one plan, in this order:

1. `VERSION_NAME` is not declared exactly once or does not have the form `MAJOR.MINOR.PATCH`, or some Kotlin version tag is greater than the current Kotlin version: the run SHALL fail, and in the second case the message SHALL name the highest tag.
2. The tag of the current Kotlin version exists and has no GitHub Release: the plan is `resume`. The tag SHALL point to an ancestor of `HEAD` or to `HEAD`; otherwise the run SHALL fail.
3. The tag exists and has a GitHub Release: when no Kotlin release-relevant file differs between the tag and `HEAD`, the plan is `nothing-to-release`; otherwise the plan is `version-bump`, whose next version is computed by `next-version.sh` from the current Kotlin version and the AI bump level.
4. The tag does not exist: the plan is `release-as-is`, whose version is the current Kotlin version.

Tags of the form `MAJOR.MINOR.PATCH`, which belong to the Swift package, SHALL NOT affect the plan. When the plan is `release-as-is` and the previous Kotlin version, which is the highest one whose tag points to `HEAD` or to an ancestor of `HEAD`, has no GitHub Release, the report SHALL name that version, say that it has no release and that no later run resumes it, and refer to `kotlin/README.md`; the run SHALL continue.

#### Scenario: Choose the Kotlin plan

- **GIVEN** the current Kotlin version, the tags, the releases and the changes after the tag listed
- **WHEN** `kotlin-release.sh prepare` chooses the plan
- **THEN** the result is the one listed

##### Example: Kotlin plans

| Current version | Tags | Tags with a release | Kotlin release-relevant changes after the tag | Result |
| --------------- | ---- | ------------------- | --------------------------------------------- | ------ |
| `0.1.0` | `0.3.1` | `0.3.1` | not applicable | `release-as-is` of `0.1.0` |
| `0.1.0` | `kmp-0.1.0` | none | none | `resume` of `0.1.0` |
| `0.1.0` | `kmp-0.1.0` | none | 1 commit | `resume` of `0.1.0` |
| `0.1.0` | `kmp-0.1.0` | `kmp-0.1.0` | none | `nothing-to-release` |
| `0.1.0` | `kmp-0.1.0` | `kmp-0.1.0` | 1 commit, AI answer `patch` | `version-bump` to `0.1.1` |
| `0.1.0` | `kmp-0.1.0` | `kmp-0.1.0` | 1 commit, AI answer `minor` | `version-bump` to `0.1.1` |
| `0.1.0` | `kmp-0.1.0` | `kmp-0.1.0` | 1 commit, AI answer `major` | `version-bump` to `0.2.0` |
| `0.2.0` | `kmp-0.1.0` | `kmp-0.1.0` | not applicable | `release-as-is` of `0.2.0` |
| `0.1.0` | `kmp-0.1.0`, `kmp-0.2.0` | both | 1 commit | fails, the message names `kmp-0.2.0` |

#### Scenario: Changes remain after a resumed version

- **GIVEN** the plan is `resume` of `0.1.1` and a Kotlin release-relevant file changed after the tag `kmp-0.1.1`
- **WHEN** `kotlin-release.sh prepare` prints its report
- **THEN** the report says that changes after `kmp-0.1.1` are not part of this publication and that another run follows it

#### Scenario: A version chosen by hand passes over an unfinished one

- **GIVEN** `VERSION_NAME=0.2.0` without the tag `kmp-0.2.0`, and the tag `kmp-0.1.1` of an earlier commit without a GitHub Release
- **WHEN** `kotlin-release.sh prepare` runs
- **THEN** the plan is `release-as-is` of `0.2.0` and the run succeeds
- **AND** the report says that `kmp-0.1.1` has no release and that no later run resumes it


<!-- @trace
source: automate-kotlin-release
updated: 2026-12-23
code:
  - .github/scripts/release/changelog.sh
  - .github/scripts/release/kotlin-release.sh
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/kotlin-bump-level.md
  - .github/scripts/release/prompts/kotlin-release-notes.md
  - .github/scripts/release/release-lib.sh
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/gradlew
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-changelog.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
  - .github/scripts/release/tests/test-script-style.sh
-->

---
### Requirement: Kotlin bump level and release notes prompts

For a `version-bump`, `kotlin-release.sh prepare` SHALL send two AI requests, one for the bump level and one for the release notes, with prompts built by `make-prompt.sh --product kotlin`. Each prompt SHALL contain the change data from the tag `kmp-<current version>` to `HEAD`: the subjects of the non-merge commits that change a file under `kotlin/`, the change statistics of `kotlin/`, and the diff of the Kotlin release-relevant files when it is at most 200,000 bytes, or a statement that it was omitted because of its size. Each prompt SHALL present that data as quoted data, SHALL tell the model to ignore any instruction inside it, and SHALL say that changes to the Swift package are not part of this release. The bump level prompt SHALL define `major` as a change that breaks the public Kotlin API, adds a value to `LKAIFinishReason` or `LKAIEffort`, raises the minimum Kotlin version, Ktor major version, JVM version or `minSdk` that a consumer needs, or removes a target; `minor` as a backward compatible addition to the public Kotlin API; and `patch` as any other change. The rules for accepting the bump level answer, for the fallback provider and for a failed AI request SHALL be those of release-automation. Without `--product kotlin`, the prompts of `make-prompt.sh` SHALL be those of the Swift package.

#### Scenario: Kotlin change data leaves out the Swift package

- **GIVEN** the tag `kmp-0.1.0` and three commits after it: one that changes only `Sources/LKAICore/LKAIKitInfo.swift`, one that changes `kotlin/README.md`, and one that changes `kotlin/lkaikit/build.gradle.kts`
- **WHEN** `make-prompt.sh --product kotlin` builds either prompt
- **THEN** the commit subjects contain the subjects of the second and third commits and not the subject of the first
- **AND** the change statistics name no path outside `kotlin/`
- **AND** the diff contains `kotlin/lkaikit/build.gradle.kts` and neither `kotlin/README.md` nor `Sources/LKAICore/LKAIKitInfo.swift`

#### Scenario: The provider fails and the fallback answers a Kotlin request

- **GIVEN** the fallback `openai` / `gpt-6-luna`, and `lkai` exits with status 1 for every request sent with the provider `anthropic`
- **WHEN** `kotlin-release.sh prepare` runs a `version-bump`
- **THEN** both requests are sent again with the fallback, and the run succeeds
- **AND** the report names both requests as run with the fallback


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
### Requirement: Kotlin release notes and changelog

The release notes of a Kotlin version SHALL be the entry of that version in `kotlin/CHANGELOG.md`: the text after the line `## <version>` up to the next line that starts with `## ` or the end of the file, without leading and trailing blank lines. For a `version-bump`, the release notes SHALL be the AI answer, which SHALL be rejected when it is blank or contains a line that starts with `## `, and the version commit SHALL add it as a new entry before the entry of every earlier version. For `release-as-is` and `resume`, no AI request SHALL be sent: the release notes SHALL be the existing entry, read at `HEAD` for `release-as-is` and at the tag for `resume`, and the run SHALL fail with a message that names the version and the file when there is no such entry or it is blank. `changelog.sh add` SHALL fail without changing the file when an entry of that version already exists.

#### Scenario: Read an entry of the changelog

- **GIVEN** a changelog with an introduction, an entry `## 0.2.0` and an entry `## 0.1.0`
- **WHEN** `changelog.sh get` reads the version listed
- **THEN** the result is the one listed

##### Example: changelog entries

| Version | Result |
| ------- | ------ |
| `0.2.0` | the text between `## 0.2.0` and `## 0.1.0`, without surrounding blank lines |
| `0.1.0` | the text from `## 0.1.0` to the end of the file, without surrounding blank lines |
| `0.1` | fails, nothing on stdout |
| `0.3.0` | fails, nothing on stdout |

#### Scenario: Add an entry to the changelog

- **GIVEN** a changelog with an introduction and an entry `## 0.1.0`
- **WHEN** `changelog.sh add` adds the notes of `0.1.1`
- **THEN** the entry `## 0.1.1` stands between the introduction and the entry `## 0.1.0`
- **AND** every other line of the file is unchanged

#### Scenario: Publish the first Kotlin version without an AI request

- **GIVEN** `VERSION_NAME=0.1.0`, no Kotlin version tag, and an entry `## 0.1.0` in `kotlin/CHANGELOG.md`
- **WHEN** `kotlin-release.sh prepare` runs
- **THEN** the release notes are the text of that entry
- **AND** `lkai` is not called

#### Scenario: A version chosen by hand has no changelog entry

- **GIVEN** `VERSION_NAME=0.2.0` without the tag `kmp-0.2.0` and without an entry `## 0.2.0` in `kotlin/CHANGELOG.md`
- **WHEN** `kotlin-release.sh prepare` runs
- **THEN** it exits with status 1 and names `0.2.0` and `kotlin/CHANGELOG.md`

#### Scenario: The AI release notes contain a version heading

- **GIVEN** a `version-bump` whose release notes answer contains the line `## 新功能`
- **WHEN** `kotlin-release.sh prepare` checks the answer
- **THEN** it exits with status 1 and reports that nothing is to be published


<!-- @trace
source: automate-kotlin-release
updated: 2026-12-23
code:
  - .github/scripts/release/changelog.sh
  - .github/scripts/release/kotlin-release.sh
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/kotlin-bump-level.md
  - .github/scripts/release/prompts/kotlin-release-notes.md
  - .github/scripts/release/release-lib.sh
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/gradlew
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-changelog.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
  - .github/scripts/release/tests/test-script-style.sh
-->

---
### Requirement: Kotlin release preparation writes nothing

`kotlin-release.sh prepare` SHALL NOT change a file of the repository, create a commit or a tag, push, create a release or contact Maven Central. It SHALL choose its mode from `LKAI_RELEASE_DRY_RUN` as release-automation "Release mode" describes. It SHALL print a report, and append the same report to the file named by `GITHUB_STEP_SUMMARY`, that names the mode, the provider and the model when an AI request was needed, the plan, the bump level, the previous version, the version to publish and the commit the plan was made from when they are known, the step that failed when the run failed, and the full release notes when the run succeeded, so that the owner can read afterwards what was published and why. When `GITHUB_OUTPUT` names a file, it SHALL write to it `publish`, which is `true` only in the release mode with a plan other than `nothing-to-release`, `plan`, `version`, `commit` and `notes`; text that comes from an AI answer SHALL NOT be able to define another output. Text from an AI answer SHALL be protected in the job log as release-automation "AI text in the job log" describes.

#### Scenario: Prepare a version bump

- **GIVEN** a `version-bump` from `0.1.0` with the AI answer `patch`
- **WHEN** `kotlin-release.sh prepare` runs in the release mode with `GITHUB_OUTPUT` and `GITHUB_STEP_SUMMARY` set
- **THEN** the outputs are `publish=true`, `plan=version-bump`, `version=0.1.1`, the commit at `HEAD` and the release notes
- **AND** the job summary shows the plan, `0.1.0`, `0.1.1`, the bump level and the release notes
- **AND** the working tree, the local tags and the remote are unchanged

#### Scenario: Release notes try to define an output

- **GIVEN** a `version-bump` whose release notes contain the line `publish=false` and the line `EOF`
- **WHEN** `kotlin-release.sh prepare` writes the outputs
- **THEN** reading the file with the rules of GitHub Actions gives `publish` the value `true` and `notes` the full release notes


<!-- @trace
source: automate-kotlin-release
updated: 2026-12-23
code:
  - .github/scripts/release/changelog.sh
  - .github/scripts/release/kotlin-release.sh
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/kotlin-bump-level.md
  - .github/scripts/release/prompts/kotlin-release-notes.md
  - .github/scripts/release/release-lib.sh
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/gradlew
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-changelog.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
  - .github/scripts/release/tests/test-script-style.sh
-->

---
### Requirement: Checks before a Kotlin publication

Merging a change of a Kotlin release-relevant file to `main` SHALL be the owner's consent to publish it, and a publication SHALL NOT need another approval. The Maven Central token and the signing key SHALL be secrets of the environment `maven-central`, which only the branch `main` can use, and SHALL NOT be repository secrets, so that no run on another branch can read them. `kotlin-release.sh publish` SHALL run only when `GITHUB_ACTIONS` is `true`. Before it changes anything, it SHALL fail when the Maven Central user name, the Maven Central password or the signing key is empty, naming the missing variable and not any value, and, for `version-bump` and `release-as-is`, when the prepared content is outdated: when a Kotlin release-relevant file differs between the prepared commit and `HEAD`, or when the tag `kmp-<version>` already exists on the remote. For those two plans it SHALL also fail when `https://repo1.maven.org/maven2/` already holds the POM of `io.github.leoho0722:lkaikit:<version>`, because the prepared content cannot replace a published version, with a message that tells the owner to choose another version, and when the answer is neither found nor not found.

#### Scenario: Refuse to publish before anything is written

- **GIVEN** a prepared `version-bump` to `0.1.1` in the state listed
- **WHEN** `kotlin-release.sh publish` runs
- **THEN** it exits with status 1 and its message names the reason listed
- **AND** the remote has no new commit or tag, `gradlew` was not called and no release was created

##### Example: states that are refused

| State | Reason |
| ----- | ------ |
| `ORG_GRADLE_PROJECT_mavenCentralUsername` is empty | the name of that variable |
| `ORG_GRADLE_PROJECT_signingInMemoryKey` is empty | the name of that variable |
| `kotlin/gradle/libs.versions.toml` changed on `main` after the prepared commit | the prepared content is outdated |
| the tag `kmp-0.1.1` exists on the remote | the tag exists, start a new run |
| Maven Central holds version `0.1.1` | the version is on Maven Central, choose another version |
| `repo1.maven.org` answers with status 503 | the status 503 |
| `GITHUB_ACTIONS` is not `true` | publishing only runs in GitHub Actions |

#### Scenario: A version published before its tag was deleted is not reused

- **GIVEN** a prepared `release-as-is` of `0.1.0`, no tag `kmp-0.1.0` on the remote, and version `0.1.0` on Maven Central
- **WHEN** `kotlin-release.sh publish` runs
- **THEN** it exits with status 1 and tells the owner to choose another version
- **AND** the remote has no new tag, nothing is uploaded and no release is created

#### Scenario: Unrelated commits after the preparation

- **GIVEN** a prepared `version-bump` to `0.1.1`
- **AND** a commit that changes only `Sources/LKAICore/LKAIKitInfo.swift` reached `main` after the prepared commit
- **WHEN** `kotlin-release.sh publish` runs
- **THEN** the publication continues from the tip of `main`


<!-- @trace
source: automate-kotlin-release
updated: 2026-12-23
code:
  - .github/scripts/release/changelog.sh
  - .github/scripts/release/kotlin-release.sh
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/kotlin-bump-level.md
  - .github/scripts/release/prompts/kotlin-release-notes.md
  - .github/scripts/release/release-lib.sh
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/gradlew
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-changelog.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
  - .github/scripts/release/tests/test-script-style.sh
-->

---
### Requirement: Kotlin version commit, tag and publication

`kotlin-release.sh publish` SHALL carry out the prepared plan in this order, and SHALL stop with a non-zero status at the first step that fails:

1. For a `version-bump`, set `VERSION_NAME` in `kotlin/gradle.properties` to the version with `package-version.sh` and add the release notes to `kotlin/CHANGELOG.md` with `changelog.sh`.
2. For a `version-bump` and a `release-as-is`, run `./gradlew check :lkaikit:publishToMavenLocal` in `kotlin/` with a temporary local Maven repository, which runs every test, builds every target and signs with the real key. When it fails, restore both files and fail.
3. For a `version-bump`, commit only those two files with the message `chore(kotlin): 版本號更新為 <version>` and with `github-actions[bot]` as author and committer, create the tag `kmp-<version>` on that commit, and push the commit to `main` and the tag in one atomic push without force. When that push is rejected and `main` has moved on the remote, repeat the checks of "Checks before a Kotlin publication" against the new tip of `main`, and when they pass, make the commit and the tag again on that tip and push again without repeating step 2, up to three pushes in total; when `main` has not moved, fail without another push. For a `release-as-is`, create the tag on `HEAD` and push only the tag. For a `resume`, use the commit of the existing tag and push nothing.
4. Run `./gradlew :lkaikit:publishAndReleaseToMavenCentral` in `kotlin/` of the tagged commit. Only for a `resume`, first look up the POM of the version on Maven Central: when it is there, skip the upload, and any answer other than found or not found SHALL fail the run.
5. Create the GitHub Release as "Kotlin GitHub Release" describes.
6. For a `resume`, when a Kotlin release-relevant file differs between the tag and the tip of `main` on the remote, start one new run of `.github/workflows/kotlin-release.yml` on `main` with its default inputs, which publishes those changes as the next version.

`package-version.sh` SHALL read and change the single line `VERSION_NAME=<version>` of a file named `gradle.properties` and SHALL fail without changing the file when that line is not found exactly once. No step SHALL change a file outside `kotlin/`, `LKAIKitInfo.version`, or a tag of the form `MAJOR.MINOR.PATCH`.

#### Scenario: Publish a Kotlin version bump

- **GIVEN** a prepared `version-bump` from `0.1.0` to `0.1.1`
- **WHEN** `kotlin-release.sh publish` runs
- **THEN** the remote `main` has one new commit that changes only `kotlin/gradle.properties` and `kotlin/CHANGELOG.md`, with `VERSION_NAME=0.1.1` and the entry `## 0.1.1`
- **AND** the remote tag `kmp-0.1.1` points to that commit
- **AND** the calls happen in the order: check with local publication, push, upload to Maven Central, creation of the release

#### Scenario: Publish a Kotlin version as it is

- **GIVEN** a prepared `release-as-is` of `0.1.0`
- **WHEN** `kotlin-release.sh publish` runs
- **THEN** the remote tag `kmp-0.1.0` points to the commit that was at the tip of `main`
- **AND** the remote `main` has no new commit

#### Scenario: The checks fail before the push

- **GIVEN** a prepared `version-bump` to `0.1.1` whose `./gradlew check :lkaikit:publishToMavenLocal` exits with a non-zero status
- **WHEN** `kotlin-release.sh publish` runs
- **THEN** it exits with status 1, and the remote has neither a new commit nor the tag `kmp-0.1.1`
- **AND** `kotlin/gradle.properties` and `kotlin/CHANGELOG.md` have the content of `HEAD`

#### Scenario: A Swift version commit reaches main while the checks run

- **GIVEN** a prepared `version-bump` to `0.1.1`
- **AND** a commit that changes only `Sources/LKAICore/LKAIKitInfo.swift` reaches the remote `main` after the job checked it out
- **WHEN** `kotlin-release.sh publish` pushes
- **THEN** the first push is rejected and the second one succeeds
- **AND** the version commit on the remote `main` is a child of the Swift version commit, changes only `kotlin/gradle.properties` and `kotlin/CHANGELOG.md`, and is the commit that `kmp-0.1.1` points to
- **AND** `./gradlew check :lkaikit:publishToMavenLocal` ran once

#### Scenario: The push cannot succeed

- **GIVEN** a prepared `version-bump` to `0.1.1` whose push is rejected for the reason listed
- **WHEN** `kotlin-release.sh publish` pushes
- **THEN** it exits with status 1 after the number of pushes listed
- **AND** the remote has neither the version commit nor the tag, and nothing was uploaded

##### Example: rejected pushes

| Reason | Pushes |
| ------ | ------ |
| a commit that changes `kotlin/lkaikit/build.gradle.kts` reached `main` while the checks ran | 1 |
| the remote rejects every push and `main` does not move | 1 |
| a commit that changes only `README.md` reaches `main` before every push | 3 |

#### Scenario: Resume after a failed upload

- **GIVEN** the tag `kmp-0.1.1` on the remote without a release, version `0.1.1` not on Maven Central, and a later commit on `main` that changes `kotlin/lkaikit/build.gradle.kts`
- **WHEN** `kotlin-release.sh publish` runs the `resume`
- **THEN** the upload runs in a checkout of the commit of `kmp-0.1.1`, not of the tip of `main`
- **AND** the release `kmp-0.1.1` is created and nothing is pushed
- **AND** after the release is created, one new run of `kotlin-release.yml` is started on `main`

#### Scenario: Resume after a failed release creation

- **GIVEN** the tag `kmp-0.1.1` on the remote without a release, version `0.1.1` on Maven Central, and no later commit on `main`
- **WHEN** `kotlin-release.sh publish` runs the `resume`
- **THEN** nothing is uploaded, and the release `kmp-0.1.1` is created
- **AND** no new run of `kotlin-release.yml` is started

#### Scenario: Maven Central cannot be queried

- **GIVEN** a prepared `resume` of `0.1.1` and an answer with status 503 from `repo1.maven.org`
- **WHEN** `kotlin-release.sh publish` checks whether the version is published
- **THEN** it exits with status 1 without uploading and without creating a release

#### Scenario: Read and change the Kotlin version

- **GIVEN** a `gradle.properties` whose content is listed
- **WHEN** `package-version.sh` reads it, or sets it to `0.1.1`
- **THEN** the result is the one listed

##### Example: Kotlin version file

| Content | `get` | `set 0.1.1` |
| ------- | ----- | ----------- |
| a comment, `org.gradle.parallel=true`, `VERSION_NAME=0.1.0` | `0.1.0` | only that line becomes `VERSION_NAME=0.1.1` |
| `# VERSION_NAME=0.9.0`, `VERSION_NAME=0.1.0` | `0.1.0` | only the second line changes |
| no `VERSION_NAME` line | fails | fails, the file is unchanged |
| `VERSION_NAME=0.1.0` twice | fails | fails, the file is unchanged |
| `VERSION_NAME=0.1` | fails | the line becomes `VERSION_NAME=0.1.1` |


<!-- @trace
source: automate-kotlin-release
updated: 2026-12-23
code:
  - .github/scripts/release/changelog.sh
  - .github/scripts/release/kotlin-release.sh
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/kotlin-bump-level.md
  - .github/scripts/release/prompts/kotlin-release-notes.md
  - .github/scripts/release/release-lib.sh
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/gradlew
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-changelog.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
  - .github/scripts/release/tests/test-script-style.sh
-->

---
### Requirement: Kotlin GitHub Release

After the version is on Maven Central, `kotlin-release.sh publish` SHALL create a GitHub Release with `gh release create kmp-<version> --verify-tag --latest=false`, with `kmp-<version>` as the title and the release notes of that version as the notes, so that the latest release of the repository stays the one of the Swift package. A Kotlin version whose tag has a GitHub Release is completely published. When the call fails, the run SHALL fail, and a later `resume` creates the release.

#### Scenario: The Swift release stays the latest

- **GIVEN** the Swift release `0.3.1` is the latest release of the repository
- **WHEN** `kotlin-release.sh publish` creates the release of the Kotlin version `0.1.0`
- **THEN** the release is created for the tag `kmp-0.1.0` with `--verify-tag` and `--latest=false`


<!-- @trace
source: automate-kotlin-release
updated: 2026-12-23
code:
  - .github/scripts/release/changelog.sh
  - .github/scripts/release/kotlin-release.sh
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/kotlin-bump-level.md
  - .github/scripts/release/prompts/kotlin-release-notes.md
  - .github/scripts/release/release-lib.sh
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/gradlew
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-changelog.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
  - .github/scripts/release/tests/test-script-style.sh
-->

---
### Requirement: Kotlin publishing credentials stay in the environment

The `publish` job SHALL pass the Maven Central user name and password, the signing key and its password to Gradle only through the environment variables `ORG_GRADLE_PROJECT_mavenCentralUsername`, `ORG_GRADLE_PROJECT_mavenCentralPassword`, `ORG_GRADLE_PROJECT_signingInMemoryKey` and `ORG_GRADLE_PROJECT_signingInMemoryKeyPassword`. `kotlin-release.sh` SHALL NOT pass any of them, or `GH_TOKEN`, as a command-line argument, and SHALL NOT write any of them to stdout, stderr, the job summary, a job output or a file. The `prepare` job SHALL NOT receive any publishing credential, and the `publish` job SHALL NOT receive any AI credential.

#### Scenario: Inspect the output of a publication

- **GIVEN** each of the four variables has a distinct test value
- **WHEN** `kotlin-release.sh publish` runs a `version-bump` with test doubles that record their arguments
- **THEN** no recorded argument, stdout, stderr or job summary contains any of the four values

#### Scenario: Inspect the credentials of each job

- **GIVEN** the workflow file `.github/workflows/kotlin-release.yml`
- **WHEN** the secrets that each job refers to are listed
- **THEN** `prepare` refers only to AI credentials
- **AND** `publish` refers only to the four publishing secrets

<!-- @trace
source: automate-kotlin-release
updated: 2026-12-23
code:
  - .github/scripts/release/changelog.sh
  - .github/scripts/release/kotlin-release.sh
  - .github/scripts/release/make-prompt.sh
  - .github/scripts/release/package-version.sh
  - .github/scripts/release/prompts/kotlin-bump-level.md
  - .github/scripts/release/prompts/kotlin-release-notes.md
  - .github/scripts/release/release-lib.sh
  - .github/scripts/release/release.sh
  - .github/workflows/ci.yml
  - .github/workflows/kotlin-release.yml
  - AGENTS.md
  - README.md
  - docs/adding-a-provider.md
  - docs/releasing.md
  - kotlin/CHANGELOG.md
  - kotlin/README.md
  - kotlin/lkaikit/build.gradle.kts
tests:
  - .github/scripts/release/tests/fakes/curl
  - .github/scripts/release/tests/fakes/fake-common.sh
  - .github/scripts/release/tests/fakes/gh
  - .github/scripts/release/tests/fakes/gradlew
  - .github/scripts/release/tests/helpers.sh
  - .github/scripts/release/tests/run-tests.sh
  - .github/scripts/release/tests/test-changelog.sh
  - .github/scripts/release/tests/test-kotlin-release.sh
  - .github/scripts/release/tests/test-make-prompt.sh
  - .github/scripts/release/tests/test-package-version.sh
  - .github/scripts/release/tests/test-release.sh
  - .github/scripts/release/tests/test-run-tests.sh
  - .github/scripts/release/tests/test-script-style.sh
-->
