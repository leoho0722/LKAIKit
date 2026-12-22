# kotlin-library Specification

## Purpose

The kotlin-library capability defines how the Kotlin Multiplatform edition of LKAIKit is built, tested and published: the Gradle project and its single library module, the targets, the Maven coordinates and their single version source, the Kotlin, JVM and Android versions, the runtime dependencies, the tests that run without network access on every target, the publication to Maven Central without consumer credentials, and the tags that mark published versions.

## Requirements

### Requirement: Kotlin library project and coordinates

The repository SHALL contain a Gradle project in `kotlin/` with a Gradle wrapper and exactly one library module, `lkaikit`, that applies the Kotlin Multiplatform plugin and the Android-KMP library plugin `com.android.kotlin.multiplatform.library`. The module SHALL have exactly these targets: Android with the namespace `io.github.leoho0722.lkaikit`, `compileSdk` 37 and `minSdk` 31; `jvm`; `iosArm64`; and `iosSimulatorArm64`. The module SHALL be published with the group `io.github.leoho0722`, the root artifact `lkaikit`, the platform artifacts `lkaikit-android`, `lkaikit-jvm`, `lkaikit-iosarm64` and `lkaikit-iossimulatorarm64`, and the version given by the `VERSION_NAME` property of `kotlin/gradle.properties`, which SHALL be the only place that declares the version. `VERSION_NAME` SHALL have the form `MAJOR.MINOR.PATCH`, where each part is a non-negative integer without leading zeros, without a `v` prefix. The public declarations SHALL be in the packages `io.github.leoho0722.lkaikit` and `io.github.leoho0722.lkaikit.anthropic` of the common source set, so that every target has the same public API, and the module SHALL compile with Kotlin's explicit API mode in strict mode.

#### Scenario: Inspect the published coordinates

- **GIVEN** `kotlin/gradle.properties` with `VERSION_NAME=0.1.0`
- **WHEN** `./gradlew :lkaikit:publishToMavenLocal` runs in `kotlin/`
- **THEN** the local Maven repository holds `io/github/leoho0722/lkaikit/0.1.0/lkaikit-0.1.0.module`
- **AND** it holds `lkaikit-android-0.1.0.aar`, `lkaikit-jvm-0.1.0.jar`, `lkaikit-iosarm64-0.1.0.klib` and `lkaikit-iossimulatorarm64-0.1.0.klib` under the directories of those artifacts for version `0.1.0`

#### Scenario: A public declaration without a visibility modifier

- **GIVEN** a top-level class in the `commonMain` source set of `lkaikit` declared without a visibility modifier
- **WHEN** the module is compiled
- **THEN** the compilation fails because of the explicit API mode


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
### Requirement: Kotlin library consumer compatibility

The `lkaikit` module SHALL be compiled with Kotlin 2.5.0. Its `jvm` target SHALL produce JVM 17 bytecode against the JDK 17 API and its Gradle module metadata SHALL declare the JVM version 17 for that target; its Android target SHALL produce JVM 17 bytecode. No main source set SHALL reference any class in the `android.*` or `java.net.http` packages. An Android application module that uses the Android Gradle plugin 9.4.1 with its built-in Kotlin 2.5.0, `compileSdk` 37 and `minSdk` 31 SHALL be able to depend on the published library and an engine artifact such as `ktor-client-okhttp`, and build its release variant with R8 enabled. A Kotlin Multiplatform module that uses Kotlin 2.5.0 and has the targets Android, `iosArm64` and `iosSimulatorArm64` SHALL be able to depend on the published library from its `commonMain` source set, compile both iOS targets, and link an iOS framework.

#### Scenario: Build a minSdk 31 Android app that uses the library

- **GIVEN** a temporary Android application module with AGP 9.4.1, Kotlin 2.5.0, `compileSdk` 37, `minSdk` 31, R8 enabled for release, and dependencies on `io.github.leoho0722:lkaikit` from the local Maven repository and on `io.ktor:ktor-client-okhttp`
- **AND** a source file that creates `LKAnthropicClient` with an OkHttp engine and calls `stream` on it
- **WHEN** `assembleRelease` of that module runs
- **THEN** the build succeeds

#### Scenario: Use the library from the common code of a Kotlin Multiplatform module

- **GIVEN** a temporary Kotlin Multiplatform module with Kotlin 2.5.0, the Android-KMP library plugin and the targets Android, `iosArm64` and `iosSimulatorArm64`, whose `commonMain` depends on `io.github.leoho0722:lkaikit` from the local Maven repository and calls `stream` on an `LKAnthropicClient` created from an engine parameter
- **AND** whose `iosMain` depends on `io.ktor:ktor-client-darwin` and passes a Darwin engine to that code, and which declares a debug framework for `iosSimulatorArm64`
- **WHEN** `compileKotlinIosArm64` and `linkDebugFrameworkIosSimulatorArm64` of that module run
- **THEN** both tasks succeed

#### Scenario: Inspect the JVM target

- **GIVEN** the published Gradle module metadata of `lkaikit-jvm`
- **WHEN** the attributes of its runtime variant are read
- **THEN** `org.gradle.jvm.version` is 17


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
### Requirement: Kotlin library runtime dependencies

Every publication of `lkaikit` SHALL declare as runtime dependencies only `org.jetbrains.kotlin:kotlin-stdlib`, `org.jetbrains.kotlinx:kotlinx-coroutines-core`, `io.ktor:ktor-client-core` and `org.jetbrains.kotlinx:kotlinx-serialization-json`, or the platform artifacts of those libraries such as `kotlinx-coroutines-core-jvm`, where `kotlinx-coroutines-core` and `ktor-client-core` are API dependencies because `Flow` and `HttpClientEngine` appear in the public API. No publication SHALL depend on any Ktor engine artifact, so that the app chooses the engine.

#### Scenario: Inspect the POM dependencies

- **GIVEN** the POMs of the five publications produced by `./gradlew :lkaikit:publishToMavenLocal`
- **WHEN** the dependencies of each POM are listed and any platform suffix such as `-jvm` or `-iosarm64` is removed from each artifact name
- **THEN** every artifact name is one of `kotlin-stdlib`, `kotlinx-coroutines-core`, `ktor-client-core` and `kotlinx-serialization-json`
- **AND** none of them is `ktor-client-okhttp`, `ktor-client-darwin`, `ktor-client-android`, `ktor-client-cio` or any other engine artifact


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
### Requirement: Kotlin library tests without network

The tests of kotlin-chat-client and kotlin-anthropic-provider SHALL be common tests. `./gradlew check` in `kotlin/` SHALL run them on the JVM, as Android host tests, and on an iOS simulator through the `iosSimulatorArm64` target, without network access, through Ktor's `MockEngine`. The tests that call the real Anthropic API SHALL call it only when the environment variable `LKAI_ANTHROPIC_API_KEY` is set in the test process; on an iOS simulator the test process receives that variable only when the caller sets `SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY`. Without the variable, the JVM and Android host test runs SHALL report those tests as skipped, and the iOS simulator test run SHALL complete them without calling the API. Because the key is not an input of the test tasks, when either `LKAI_ANTHROPIC_API_KEY` or `SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY` is set in the environment of the Gradle build, every test task SHALL run instead of being reported up to date or taken from the build cache, and its result SHALL NOT be stored in the build cache, so that a run with a key always calls the API.

#### Scenario: Run the checks without an API key

- **GIVEN** an environment without `LKAI_ANTHROPIC_API_KEY` and without `SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY`
- **WHEN** `./gradlew check` runs in `kotlin/`
- **THEN** it exits with status 0 after running more than zero tests on each of the JVM, the Android host and the iOS simulator
- **AND** the JVM and Android host test reports list the live Anthropic tests as skipped

#### Scenario: Run a test task twice with an API key

- **GIVEN** an environment where `LKAI_ANTHROPIC_API_KEY` or `SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY` is set
- **AND** a test task whose inputs have not changed since its last run, or whose outputs were stored in the build cache
- **WHEN** the task runs again
- **THEN** Gradle executes it, and does not report it as up to date or taken from the build cache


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
### Requirement: Kotlin library publication to Maven Central

The `lkaikit` module SHALL be publishable to Maven Central through the Central Portal as signed publications: the root publication with its Gradle module metadata and POM, and one publication for each target with its AAR, jar or klib, sources jar, javadoc jar, POM and Gradle module metadata. The POMs SHALL name the library, describe it, link `https://github.com/leoho0722/LKAIKit`, declare the MIT license, name the developer `leoho0722`, and give the SCM URL. The publishing credentials and the signing key SHALL come only from Gradle properties or environment variables outside the repository, and the repository SHALL NOT contain them. An app SHALL be able to resolve a published version with only `google()` and `mavenCentral()` in its repositories and no credentials. Publishing SHALL NOT be part of `./gradlew check`, and `./gradlew :lkaikit:publishToMavenLocal` SHALL succeed without any credentials or signing key. Because a version on Maven Central can be neither replaced nor deleted, every task that publishes to Maven Central SHALL first run the task `checkReleaseState`, before any test task, and then `check`, and SHALL fail before uploading anything when the git working tree has changes or untracked files, when `HEAD` is not the commit of `main` on `origin`, when `VERSION_NAME` is not `MAJOR.MINOR.PATCH`, when the `VERSION_NAME` in effect differs from the one in `kotlin/gradle.properties`, such as when a command line property overrides it, when the tag `kmp-<VERSION_NAME>` exists locally or on `origin`, or when a test fails. `publishToMavenLocal` SHALL NOT depend on these checks.

#### Scenario: Publish locally without credentials

- **GIVEN** a machine without `mavenCentralUsername`, `mavenCentralPassword` or a signing key
- **WHEN** `./gradlew :lkaikit:publishToMavenLocal` runs in `kotlin/`
- **THEN** it succeeds
- **AND** the local repository holds a POM and a Gradle module metadata file for each of `lkaikit`, `lkaikit-android`, `lkaikit-jvm`, `lkaikit-iosarm64` and `lkaikit-iossimulatorarm64`
- **AND** it holds a sources jar and a javadoc jar for each of the four platform artifacts

#### Scenario: Refuse to publish a state that cannot be released

- **GIVEN** a repository in a state listed below, where `kotlin/gradle.properties` has `VERSION_NAME=0.1.0` unless the row says otherwise
- **WHEN** `./gradlew :lkaikit:checkReleaseState` runs in `kotlin/`
- **THEN** it fails or succeeds as listed, and each failure names its reason

##### Example: release states

| State | Result |
| ----- | ------ |
| clean, `HEAD` equals `main` on `origin`, no tag `kmp-0.1.0` | succeeds |
| an untracked file in the working tree | fails |
| `HEAD` has a commit that `main` on `origin` does not have | fails |
| `VERSION_NAME` is `0.1` | fails |
| `-PVERSION_NAME=0.1.1` is given on the command line | fails |
| the tag `kmp-0.1.0` exists locally | fails |
| the tag `kmp-0.1.0` exists only on `origin` | fails |

#### Scenario: Resolve a published version

- **GIVEN** `io.github.leoho0722:lkaikit:0.1.0` has been released on Maven Central
- **WHEN** an Android project with only `google()` and `mavenCentral()` as repositories and no credentials resolves that dependency
- **THEN** the resolution succeeds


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
### Requirement: Kotlin library release tags

Each version of `lkaikit` published to Maven Central SHALL be marked by a git tag named `kmp-<VERSION_NAME>`, such as `kmp-0.1.0`, that points to the commit the version was built from, and the `VERSION_NAME` in `kotlin/gradle.properties` of that commit SHALL equal the version in the tag name. A version SHALL be published at most once.

#### Scenario: Inspect a Kotlin release tag

- **GIVEN** the tag `kmp-0.1.0`
- **WHEN** `git show kmp-0.1.0:kotlin/gradle.properties` is inspected
- **THEN** it contains `VERSION_NAME=0.1.0`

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