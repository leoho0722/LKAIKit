## MODIFIED Requirements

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
