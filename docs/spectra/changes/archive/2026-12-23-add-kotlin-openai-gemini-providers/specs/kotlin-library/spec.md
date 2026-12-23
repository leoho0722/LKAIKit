## MODIFIED Requirements

### Requirement: Kotlin library project and coordinates

The repository SHALL contain a Gradle project in `kotlin/` with a Gradle wrapper and exactly one library module, `lkaikit`, that applies the Kotlin Multiplatform plugin and the Android-KMP library plugin `com.android.kotlin.multiplatform.library`. The module SHALL have exactly these targets: Android with the namespace `io.github.leoho0722.lkaikit`, `compileSdk` 37 and `minSdk` 31; `jvm`; `iosArm64`; and `iosSimulatorArm64`. The module SHALL be published with the group `io.github.leoho0722`, the root artifact `lkaikit`, the platform artifacts `lkaikit-android`, `lkaikit-jvm`, `lkaikit-iosarm64` and `lkaikit-iossimulatorarm64`, and the version given by the `VERSION_NAME` property of `kotlin/gradle.properties`, which SHALL be the only place that declares the version. `VERSION_NAME` SHALL have the form `MAJOR.MINOR.PATCH`, where each part is a non-negative integer without leading zeros, without a `v` prefix. The public declarations SHALL be in the packages `io.github.leoho0722.lkaikit`, `io.github.leoho0722.lkaikit.anthropic`, `io.github.leoho0722.lkaikit.openai` and `io.github.leoho0722.lkaikit.gemini` of the common source set, so that every target has the same public API, and the module SHALL compile with Kotlin's explicit API mode in strict mode. In the main source sets, a file of `io.github.leoho0722.lkaikit` SHALL NOT refer to any provider package, and a file of a provider package SHALL NOT refer to another provider package.

#### Scenario: Inspect the published coordinates

- **GIVEN** `kotlin/gradle.properties` with `VERSION_NAME=0.1.0`
- **WHEN** `./gradlew :lkaikit:publishToMavenLocal` runs in `kotlin/`
- **THEN** the local Maven repository holds `io/github/leoho0722/lkaikit/0.1.0/lkaikit-0.1.0.module`
- **AND** it holds `lkaikit-android-0.1.0.aar`, `lkaikit-jvm-0.1.0.jar`, `lkaikit-iosarm64-0.1.0.klib` and `lkaikit-iossimulatorarm64-0.1.0.klib` under the directories of those artifacts for version `0.1.0`

#### Scenario: Keep the providers independent of each other

- **GIVEN** the source files of the main source sets of `lkaikit`
- **WHEN** the names of the provider packages are searched in each file
- **THEN** no file of the package `io.github.leoho0722.lkaikit` contains the name of a provider package
- **AND** no file of a provider package contains the name of another provider package

#### Scenario: A public declaration without a visibility modifier

- **GIVEN** a top-level class in the `commonMain` source set of `lkaikit` declared without a visibility modifier
- **WHEN** the module is compiled
- **THEN** the compilation fails because of the explicit API mode

---
### Requirement: Kotlin library tests without network

The tests of kotlin-chat-client, kotlin-anthropic-provider, kotlin-openai-provider and kotlin-gemini-provider SHALL be common tests, except for behavior that not every platform has. `./gradlew check` in `kotlin/` SHALL run them on the JVM, as Android host tests, and on an iOS simulator through the `iosSimulatorArm64` target, without network access, through Ktor's `MockEngine`. The tests that call the real API of a provider SHALL call it only when the environment variable of that provider listed below is set in the test process; on an iOS simulator the test process receives that variable only when the caller sets the same name with the prefix `SIMCTL_CHILD_`. Without the variable, the JVM and Android host test runs SHALL report those tests as skipped, and the iOS simulator test run SHALL complete them without calling the API. Because the keys are not inputs of the test tasks, when the environment of the Gradle build has a non-empty variable whose name starts with `LKAI_` or `SIMCTL_CHILD_LKAI_` and ends with `_API_KEY`, every test task SHALL run instead of being reported up to date or taken from the build cache, and its result SHALL NOT be stored in the build cache, so that a run with a key always calls the API.

| Provider | Environment variable |
| -------- | -------------------- |
| Anthropic | `LKAI_ANTHROPIC_API_KEY` |
| OpenAI | `LKAI_OPENAI_API_KEY` |
| Gemini | `LKAI_GEMINI_API_KEY` |

#### Scenario: Run the checks without an API key

- **GIVEN** an environment without any variable listed in the table, with or without the prefix `SIMCTL_CHILD_`
- **WHEN** `./gradlew check` runs in `kotlin/`
- **THEN** it exits with status 0 after running more than zero tests on each of the JVM, the Android host and the iOS simulator
- **AND** the JVM and Android host test reports list the live tests of all three providers as skipped

#### Scenario: Run a test task twice with an API key

- **GIVEN** an environment where one variable listed in the table is set, with or without the prefix `SIMCTL_CHILD_`
- **AND** a test task whose inputs have not changed since its last run, or whose outputs were stored in the build cache
- **WHEN** the task runs again
- **THEN** Gradle executes it, and does not report it as up to date or taken from the build cache
