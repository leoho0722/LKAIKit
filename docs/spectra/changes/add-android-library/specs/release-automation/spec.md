## MODIFIED Requirements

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
