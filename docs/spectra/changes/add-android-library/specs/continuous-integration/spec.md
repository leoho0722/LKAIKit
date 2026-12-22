## ADDED Requirements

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
