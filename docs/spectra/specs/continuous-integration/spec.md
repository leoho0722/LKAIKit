# continuous-integration Specification

## Purpose

The continuous-integration capability defines the checks that run on every pull request, so that a change reaches `main` only after they pass, without using any real AI API key.

## Requirements

### Requirement: Pull request workflow trigger and runner

The repository SHALL provide a GitHub Actions workflow at `.github/workflows/ci.yml` that runs for every pull request on the `opened`, `synchronize` and `reopened` activity types, whatever files the pull request changes. Its job SHALL run on the GitHub-hosted runner labeled `xcode-27`, SHALL be granted only the `contents: read` permission, and SHALL stop after 30 minutes. A newer run for the same pull request SHALL cancel the run that is still in progress for it.

#### Scenario: Open a pull request

- **GIVEN** a branch that changes `Sources/LKAICore/LKAIKitInfo.swift`
- **WHEN** a pull request is opened from that branch
- **THEN** the CI workflow starts one job on a runner labeled `xcode-27`
- **AND** the job runs the setup action smoke check and the unit tests

#### Scenario: Open a pull request that changes only Spectra documents

- **GIVEN** a branch whose only changed file is `docs/spectra/changes/x/tasks.md`
- **WHEN** a pull request is opened from that branch
- **THEN** the CI workflow runs the same job as for any other pull request

#### Scenario: Push a new commit while a run is in progress

- **GIVEN** a CI run for a pull request is in progress
- **WHEN** a new commit is pushed to the branch of that pull request
- **THEN** the in-progress run is cancelled
- **AND** a new run starts for the new commit


<!-- @trace
source: 01-add-ci
updated: 2026-11-24
code:
  - .github/workflows/ci.yml
  - action.yml
  - docs/adding-a-provider.md
-->

---
### Requirement: Unit tests without real API keys

The CI job SHALL run `swift test` at the package root. It SHALL NOT define any environment variable whose name starts with `LKAI_` and ends with `_API_KEY`, SHALL NOT define `LKAI_CODEX_ACCESS_TOKEN`, and SHALL NOT reference any repository secret, so the tests that need a real API key or a real Codex access token are reported as skipped through their existing `.enabled(if:)` conditions. The job SHALL fail when `swift test` exits with a non-zero status.

#### Scenario: Run the unit tests on a pull request

- **GIVEN** a pull request whose code passes every test that does not need a real API key or a real Codex access token
- **WHEN** the CI job runs `swift test`
- **THEN** `swift test` exits with status 0
- **AND** every test whose `.enabled(if:)` condition reads an `LKAI_*_API_KEY` environment variable or `LKAI_CODEX_ACCESS_TOKEN` is reported as skipped
- **AND** the tests in `LKOpenAICodexClientLiveTests` are reported as skipped

#### Scenario: A unit test fails

- **GIVEN** a pull request that makes one test in `LKAICoreTests` fail
- **WHEN** the CI job runs `swift test`
- **THEN** the job fails
- **AND** the pull request shows the CI check as failed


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
### Requirement: Setup action smoke check

The CI job SHALL use the setup action of the same commit with `uses: ./` after the checkout and before any step that builds the package, so that the action runs in a clean checkout as it does in other workflows. It SHALL then run `lkai -v` from a working directory outside the package root. The job SHALL fail unless that command exits with status 0, its output matches `^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$`, and the output equals the action's `version` output, and unless the action's `path` output names an executable file whose last path component is `lkai` and that prints the same output when run with `-v`.

#### Scenario: Smoke check the setup action

- **GIVEN** a pull request whose `LKAIKitInfo.version` is `0.1.0`
- **WHEN** the CI job runs the setup action and then runs `lkai -v` in the runner's temporary directory
- **THEN** the command prints `0.1.0` and exits with status 0
- **AND** the action's `version` output is `0.1.0`
- **AND** the file named by the action's `path` output is executable, its last path component is `lkai`, and it prints `0.1.0` when run with `-v`

#### Scenario: The action looks for lkai in the debug build directory

- **GIVEN** a version of the setup action that builds the release configuration but takes the directory of the debug configuration
- **WHEN** the CI job runs the action in a clean checkout, before any other build
- **THEN** the action fails because that directory has no `lkai`
- **AND** the job fails

<!-- @trace
source: 01-add-ci
updated: 2026-11-24
code:
  - .github/workflows/ci.yml
  - action.yml
  - docs/adding-a-provider.md
-->

---
### Requirement: Release script tests in CI

The CI job SHALL run `.github/scripts/release/tests/run-tests.sh` with the runner's default `bash`, after `swift test`, in the job that runs on the same runner label as the release workflow, so that the release scripts are tested with the shell and tools that the release workflow uses. The job SHALL fail when that script exits with a non-zero status. Values that the release script tests set inside their own processes, such as the test key `sk-test-secret`, are not environment variables that the CI job defines in the sense of "Unit tests without real API keys". The rules for the tests themselves are in release-automation "Release script test isolation".

#### Scenario: Run the release script tests

- **GIVEN** a pull request whose release scripts satisfy every test in `.github/scripts/release/tests/`
- **WHEN** the CI job runs `.github/scripts/release/tests/run-tests.sh`
- **THEN** the script exits with status 0

#### Scenario: A release script test fails

- **GIVEN** a pull request that changes `next-version.sh` so that `0.1.0` with `patch` no longer yields `0.1.1`
- **WHEN** the CI job runs `.github/scripts/release/tests/run-tests.sh`
- **THEN** the script exits with a non-zero status
- **AND** the job fails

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
### Requirement: Kotlin library checks in CI

The repository SHALL provide a GitHub Actions workflow at `.github/workflows/kotlin.yml` that runs for every pull request on the `opened`, `synchronize` and `reopened` activity types, whatever files the pull request changes. Its job SHALL run on the GitHub-hosted runner labeled `xcode-27`, because the iOS simulator tests need macOS, SHALL be granted only the `contents: read` permission, SHALL stop after 30 minutes, and a newer run for the same pull request SHALL cancel the run that is still in progress for it. The job SHALL set up JDK 17, validate the Gradle wrapper, and run `./gradlew check :lkaikit:compileKotlinIosArm64` in `kotlin/`, which runs the tests on the JVM, as Android host tests and on an iOS simulator and compiles the `iosArm64` target, which runs only on devices, has no test task and is not compiled by `check`; the job SHALL fail when that command exits with a non-zero status. It SHALL NOT define any environment variable whose name contains `LKAI_` and ends with `_API_KEY` and SHALL NOT reference any repository secret, so that the tests that call a real API do not call it. Every action the workflow uses SHALL be pinned to a full commit SHA. The workflow `.github/workflows/ci.yml` SHALL remain unchanged by this requirement.

#### Scenario: Open a pull request that changes the Kotlin library

- **GIVEN** a branch that changes a file under `kotlin/lkaikit/src/commonMain/`
- **WHEN** a pull request is opened from that branch
- **THEN** the workflow at `.github/workflows/kotlin.yml` runs `./gradlew check :lkaikit:compileKotlinIosArm64` in `kotlin/` on a runner labeled `xcode-27`
- **AND** the workflow at `.github/workflows/ci.yml` also runs

#### Scenario: Open a pull request that changes only Swift sources

- **GIVEN** a branch whose only changed file is `Sources/LKAICore/LKAIKitInfo.swift`
- **WHEN** a pull request is opened from that branch
- **THEN** the workflow at `.github/workflows/kotlin.yml` runs the same job as for any other pull request

#### Scenario: A Kotlin test fails

- **GIVEN** a pull request that makes one test of `lkaikit` fail on any of the JVM, the Android host or the iOS simulator
- **WHEN** the job runs `./gradlew check :lkaikit:compileKotlinIosArm64`
- **THEN** the job fails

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