## MODIFIED Requirements

### Requirement: Kotlin library publication to Maven Central

The `lkaikit` module SHALL be publishable to Maven Central through the Central Portal as signed publications: the root publication with its Gradle module metadata and POM, and one publication for each target with its AAR, jar or klib, sources jar, javadoc jar, POM and Gradle module metadata. The POMs SHALL name the library, describe it, link `https://github.com/leoho0722/LKAIKit`, declare the MIT license, name the developer `leoho0722`, and give the SCM URL. The publishing credentials and the signing key SHALL come only from Gradle properties or environment variables outside the repository, and the repository SHALL NOT contain them. An app SHALL be able to resolve a published version with only `google()` and `mavenCentral()` in its repositories and no credentials. Publishing SHALL NOT be part of `./gradlew check`, and `./gradlew :lkaikit:publishToMavenLocal` SHALL succeed without any credentials or signing key. Because a version on Maven Central can be neither replaced nor deleted, every task that publishes to Maven Central SHALL first run the task `checkReleaseState`, before any test task, and then `check`, and SHALL fail before uploading anything when the git working tree has changes or untracked files, when `HEAD` is not in the history of `main` on `origin`, when `VERSION_NAME` is not `MAJOR.MINOR.PATCH`, when the `VERSION_NAME` in effect differs from the one in `kotlin/gradle.properties`, such as when a command line property overrides it, when the tag `kmp-<VERSION_NAME>` does not exist on `origin` or does not point to `HEAD` there, or when a test fails. A build that publishes and releases a version SHALL end with status 0 only after the Central Portal reports the version as published. `publishToMavenLocal` SHALL NOT depend on these checks.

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
| clean, the tag `kmp-0.1.0` on `origin` points to `HEAD`, `HEAD` equals `main` on `origin` | succeeds |
| clean, the tag `kmp-0.1.0` on `origin` points to `HEAD`, `main` on `origin` has later commits | succeeds |
| an untracked file in the working tree | fails |
| the tag `kmp-0.1.0` on `origin` points to `HEAD`, and `HEAD` is not in the history of `main` on `origin` | fails |
| `VERSION_NAME` is `0.1` | fails |
| `-PVERSION_NAME=0.1.1` is given on the command line | fails |
| the tag `kmp-0.1.0` exists only locally | fails |
| no tag `kmp-0.1.0` exists | fails |
| the tag `kmp-0.1.0` on `origin` points to another commit | fails |

#### Scenario: Resolve a published version

- **GIVEN** `io.github.leoho0722:lkaikit:0.1.0` has been released on Maven Central
- **WHEN** an Android project with only `google()` and `mavenCentral()` as repositories and no credentials resolves that dependency
- **THEN** the resolution succeeds

### Requirement: Kotlin library release tags

Each version of `lkaikit` published to Maven Central SHALL be marked by a git tag named `kmp-<VERSION_NAME>`, such as `kmp-0.1.0`, that points to the commit the version was built from, and the `VERSION_NAME` in `kotlin/gradle.properties` of that commit SHALL equal the version in the tag name. The tag SHALL be on `origin` before the version is uploaded, so that an interrupted publication continues from the same commit. A tag without a GitHub Release marks a version whose publication is not complete, as kotlin-release-automation "Kotlin release plan" describes. A version SHALL be published at most once.

#### Scenario: Inspect a Kotlin release tag

- **GIVEN** the tag `kmp-0.1.0`
- **WHEN** `git show kmp-0.1.0:kotlin/gradle.properties` is inspected
- **THEN** it contains `VERSION_NAME=0.1.0`

#### Scenario: A Kotlin tag whose publication is not complete

- **GIVEN** the tag `kmp-0.1.1` on `origin` and no GitHub Release for it
- **WHEN** the Kotlin release workflow chooses its plan while `VERSION_NAME` on `main` is `0.1.1`
- **THEN** it resumes the publication of the commit that `kmp-0.1.1` points to
- **AND** it does not create another tag or version
