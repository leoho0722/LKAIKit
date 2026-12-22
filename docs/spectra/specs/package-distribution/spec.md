# package-distribution Specification

## Purpose

The package-distribution capability defines how LKAIKit is delivered to app projects as a Swift Package library product. It guarantees the supported platforms, a single import entry point, a single source of the package version, a fixed module dependency direction, and a library build graph that contains no external packages.

## Requirements

### Requirement: Library product for app integration

The package SHALL provide a library product named `LKAIKit` that builds for iOS 26.0 or later and for macOS 26.0 or later, and the manifest SHALL declare exactly iOS 26.0 and macOS 26.0 as its minimum platforms.

#### Scenario: Build the library for an iOS simulator

- **GIVEN** a checkout of the LKAIKit package that contains `.swiftpm/xcode/package.xcworkspace`
- **WHEN** the `LKAIKit` scheme of that workspace is built for an iOS 26 simulator destination
- **THEN** the build succeeds

#### Scenario: Build the library for macOS

- **GIVEN** a checkout of the LKAIKit package on macOS 26
- **WHEN** `swift build` runs at the package root
- **THEN** the build succeeds

#### Scenario: Inspect the declared minimum platforms

- **GIVEN** the package manifest
- **WHEN** the manifest is inspected with `swift package dump-package`
- **THEN** the declared platforms are exactly iOS 26.0 and macOS 26.0


<!-- @trace
source: add-swift-package-foundation
updated: 2026-11-21
code:
  - .swiftpm/xcode/package.xcworkspace/contents.xcworkspacedata
  - Package.resolved
  - Package.swift
  - Sources/LKAICore/LKAIKitInfo.swift
  - Sources/LKAIKit/Exports.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Tests/LKAICoreTests/LKAIKitInfoTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitTests/ExportsTests.swift
-->

---
### Requirement: Single import entry point

Code that imports only the `LKAIKit` module SHALL be able to use every public declaration of every library target that the `LKAIKit` target depends on, without importing those targets directly.

#### Scenario: Use a core declaration through the umbrella module

- **GIVEN** a source file whose only LKAIKit-related import statement is `import LKAIKit`
- **WHEN** the file references `LKAIKitInfo.version`, which `LKAICore` declares
- **THEN** the file compiles without an `import LKAICore` statement


<!-- @trace
source: add-swift-package-foundation
updated: 2026-11-21
code:
  - .swiftpm/xcode/package.xcworkspace/contents.xcworkspacedata
  - Package.resolved
  - Package.swift
  - Sources/LKAICore/LKAIKitInfo.swift
  - Sources/LKAIKit/Exports.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Tests/LKAICoreTests/LKAIKitInfoTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitTests/ExportsTests.swift
-->

---
### Requirement: Package version information

The `LKAIKit` library SHALL expose the package version as `LKAIKitInfo.version`, a string in the form `MAJOR.MINOR.PATCH` where each part is a non-negative integer without leading zeros and the string has no `v` prefix.

#### Scenario: Read the package version

- **GIVEN** a module that imports `LKAIKit`
- **WHEN** the module reads `LKAIKitInfo.version`
- **THEN** the value matches the pattern `^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$`


<!-- @trace
source: add-swift-package-foundation
updated: 2026-11-21
code:
  - .swiftpm/xcode/package.xcworkspace/contents.xcworkspacedata
  - Package.resolved
  - Package.swift
  - Sources/LKAICore/LKAIKitInfo.swift
  - Sources/LKAIKit/Exports.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Tests/LKAICoreTests/LKAIKitInfoTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitTests/ExportsTests.swift
-->

---
### Requirement: Library free of external package dependencies

The `LKAIKit` target and every target reachable from it through target dependencies SHALL depend only on targets declared in this package, so that building the `LKAIKit` library product never builds a third-party package.

#### Scenario: Inspect the library build graph

- **GIVEN** the package manifest
- **WHEN** the target dependencies are inspected with `swift package dump-package`
- **THEN** every dependency of `LKAIKit` and of each target reachable from `LKAIKit` names a target declared in this package


<!-- @trace
source: add-swift-package-foundation
updated: 2026-11-21
code:
  - .swiftpm/xcode/package.xcworkspace/contents.xcworkspacedata
  - Package.resolved
  - Package.swift
  - Sources/LKAICore/LKAIKitInfo.swift
  - Sources/LKAIKit/Exports.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Tests/LKAICoreTests/LKAIKitInfoTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitTests/ExportsTests.swift
-->

---
### Requirement: Module dependency direction

In this requirement, a library target is a target that the manifest declares with `.target`, which excludes `.executableTarget` and `.testTarget` declarations. The `LKAICore` target SHALL NOT depend on any target or package. Every library target other than `LKAICore` and `LKAIKit` SHALL depend only on `LKAICore`. The `LKAIKit` target SHALL depend only on library targets of this package. Among the targets of this package, the `LKAIKitCLI` target SHALL depend only on `LKAIKit`.

#### Scenario: Inspect target dependency direction

- **GIVEN** the package manifest
- **WHEN** the target dependencies are inspected with `swift package dump-package`
- **THEN** the dependency list of `LKAICore` is empty
- **AND** every library target other than `LKAICore` and `LKAIKit` lists only `LKAICore` as a dependency
- **AND** every dependency of `LKAIKit` is a library target of this package
- **AND** the only dependency of `LKAIKitCLI` that is a target of this package is `LKAIKit`

<!-- @trace
source: add-swift-package-foundation
updated: 2026-11-21
code:
  - .swiftpm/xcode/package.xcworkspace/contents.xcworkspacedata
  - Package.resolved
  - Package.swift
  - Sources/LKAICore/LKAIKitInfo.swift
  - Sources/LKAIKit/Exports.swift
  - Sources/LKAIKitCLI/LKAICommand.swift
  - Tests/LKAICoreTests/LKAIKitInfoTests.swift
  - Tests/LKAIKitCLITests/LKAICommandTests.swift
  - Tests/LKAIKitTests/ExportsTests.swift
-->

---
### Requirement: Test support stays out of the library build

The `LKAITestSupport` target SHALL NOT belong to any product, SHALL depend only on `LKAICore`, and SHALL NOT be a dependency of `LKAIKit` or of any target reachable from `LKAIKit`, so that test doubles never ship inside an app that depends on the `LKAIKit` library product.

#### Scenario: Inspect the manifest for the test support target

- **GIVEN** the package manifest
- **WHEN** the products and target dependencies are inspected with `swift package dump-package`
- **THEN** no product lists `LKAITestSupport` as one of its targets
- **AND** the dependency list of `LKAITestSupport` contains only `LKAICore`
- **AND** `LKAITestSupport` is not reachable from `LKAIKit` through target dependencies

<!-- @trace
source: add-chat-abstraction-anthropic
updated: 2026-11-22
code:
  - Package.swift
  - Sources/LKAIAnthropic/LKAnthropicClient.swift
  - Sources/LKAIAnthropic/LKAnthropicErrorBody.swift
  - Sources/LKAIAnthropic/LKAnthropicMessagesRequestBody.swift
  - Sources/LKAIAnthropic/LKAnthropicRefusalFallback.swift
  - Sources/LKAIAnthropic/LKAnthropicStreamEvent.swift
  - Sources/LKAIAnthropic/LKAnthropicStreamState.swift
  - Sources/LKAICore/Chat/LKAIChatClientProtocol.swift
  - Sources/LKAICore/Chat/LKAIChatCompletion.swift
  - Sources/LKAICore/Chat/LKAIChatRequest.swift
  - Sources/LKAICore/Chat/LKAIChatResponse.swift
  - Sources/LKAICore/Chat/LKAIChatStream.swift
  - Sources/LKAICore/Chat/LKAIChatStreamEvent.swift
  - Sources/LKAICore/Chat/LKAIError.swift
  - Sources/LKAICore/Chat/LKAIFinishReason.swift
  - Sources/LKAICore/Chat/LKAIMessage.swift
  - Sources/LKAICore/Chat/LKAIMessageRole.swift
  - Sources/LKAICore/Chat/LKAIUsage.swift
  - Sources/LKAICore/Networking/LKAIHTTPClient.swift
  - Sources/LKAICore/Networking/LKAIHTTPLineSplitter.swift
  - Sources/LKAICore/Networking/LKAIHTTPLines.swift
  - Sources/LKAICore/Networking/LKAIHTTPResponse.swift
  - Sources/LKAICore/Networking/LKAIServerSentEvent.swift
  - Sources/LKAICore/Networking/LKAIServerSentEventParser.swift
  - Sources/LKAICore/Resources/Localizable.xcstrings
  - Sources/LKAIKit/Exports.swift
  - Sources/LKAITestSupport/LKAIMockHTTPClient.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientCancellationTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientLiveTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientStreamTests.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTestSupport.swift
  - Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift
  - Tests/LKAICoreTests
  - Tests/LKAICoreTests/LKAIChatClientProtocolTests.swift
  - Tests/LKAICoreTests/LKAIChatRequestTests.swift
  - Tests/LKAICoreTests/LKAIChatStreamTests.swift
  - Tests/LKAICoreTests/LKAIErrorTests.swift
  - Tests/LKAICoreTests/LKAIHTTPClientTests.swift
  - Tests/LKAICoreTests/LKAIHTTPLineSplitterTests.swift
  - Tests/LKAICoreTests/LKAIServerSentEventParserTests.swift
  - Tests/LKAICoreTests/Networking/LKAIHTTPClientTestSupport.swift
  - Tests/LKAICoreTests/Networking/LKAIHTTPClientTests.swift
  - Tests/LKAICoreTests/Networking/LKAIHTTPLinesTestSupport.swift
  - Tests/LKAICoreTests/Networking/LKAIHTTPLinesTests.swift
  - Tests/LKAICoreTests/Networking/LKAIHTTPResponseTests.swift
  - Tests/LKAIKitTests/ExportsTests.swift
-->

---
### Requirement: Release tag matches the package version

Every release tag of the Swift package, which is every tag of the repository whose name has the form `MAJOR.MINOR.PATCH`, SHALL be named exactly the value of `LKAIKitInfo.version` in the commit that the tag points to, in the `MAJOR.MINOR.PATCH` form without a `v` prefix, so that an app that resolves LKAIKit by a version tag builds a library whose `LKAIKitInfo.version` equals that tag. Tags of the Kotlin edition, named `kmp-<version>`, do not have that form and are governed by kotlin-library "Kotlin library release tags".

#### Scenario: Inspect a release tag

- **GIVEN** the release tag `0.1.1` created by the release workflow
- **WHEN** `git show 0.1.1:Sources/LKAICore/LKAIKitInfo.swift` is inspected
- **THEN** the declaration of `LKAIKitInfo.version` has the value `0.1.1`
- **AND** `lkai -v` built from that commit prints `0.1.1`

#### Scenario: A Kotlin edition tag is not a Swift package version

- **GIVEN** the current version `0.1.0` has a tag and that tag has a release
- **AND** a later commit that changes `kotlin/gradle.properties` has the tag `kmp-9.9.9`
- **WHEN** `release.sh` reads the version tags and chooses the plan
- **THEN** `kmp-9.9.9` is not one of the version tags, so the run does not fail for a tag greater than the current version
- **AND** the plan is nothing to release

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