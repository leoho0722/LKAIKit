## MODIFIED Requirements

### Requirement: Release tag matches the package version

Every release tag of the Swift package, which is every tag of the repository whose name has the form `MAJOR.MINOR.PATCH`, SHALL be named exactly the value of `LKAIKitInfo.version` in the commit that the tag points to, in the `MAJOR.MINOR.PATCH` form without a `v` prefix, so that an app that resolves LKAIKit by a version tag builds a library whose `LKAIKitInfo.version` equals that tag. Tags of the Kotlin edition, named `kotlin-<version>`, do not have that form and are governed by kotlin-library "Kotlin library release tags".

#### Scenario: Inspect a release tag

- **GIVEN** the release tag `0.1.1` created by the release workflow
- **WHEN** `git show 0.1.1:Sources/LKAICore/LKAIKitInfo.swift` is inspected
- **THEN** the declaration of `LKAIKitInfo.version` has the value `0.1.1`
- **AND** `lkai -v` built from that commit prints `0.1.1`

#### Scenario: A Kotlin edition tag is not a Swift package version

- **GIVEN** the current version `0.1.0` has a tag and that tag has a release
- **AND** a later commit that changes `kotlin/gradle.properties` has the tag `kotlin-9.9.9`
- **WHEN** `release.sh` reads the version tags and chooses the plan
- **THEN** `kotlin-9.9.9` is not one of the version tags, so the run does not fail for a tag greater than the current version
- **AND** the plan is nothing to release
