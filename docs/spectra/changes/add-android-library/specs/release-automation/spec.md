## MODIFIED Requirements

### Requirement: Release-neutral files

A release-neutral file is a file whose path from the repository root is under `docs/spectra/` or under `kotlin/`, or is exactly `README.md`, `CLAUDE.md` or `AGENTS.md`. Outside `docs/spectra/` and `kotlin/`, a file with one of those three names in a subdirectory, such as `docs/README.md`, SHALL NOT be release-neutral. The release workflow trigger and the release plan SHALL use this same set: the `paths-ignore` list of `.github/workflows/release.yml` SHALL hold exactly one pattern that matches every file under `docs/spectra/`, exactly one pattern that matches every file under `kotlin/`, exactly one pattern for each of `README.md`, `CLAUDE.md` and `AGENTS.md`, and no other pattern, and for every pattern in that list, `release.sh` SHALL treat a change to a file that matches the pattern as a change to a release-neutral file. `release.sh` SHALL apply the set on every run, including a run started with `workflow_dispatch`, which `paths-ignore` does not filter.

#### Scenario: Decide whether a push to main runs the workflow

- **GIVEN** a push to `main` that changes the files listed
- **WHEN** GitHub evaluates the triggers of the release workflow
- **THEN** the workflow runs or does not run as listed

##### Example: changed files and whether the workflow runs

| Files changed by the push | Workflow runs |
| ------------------------- | ------------- |
| `docs/spectra/changes/x/tasks.md` | no |
| `docs/spectra/changes/x/tasks.md`, `docs/spectra/specs/cli-chat/spec.md` | no |
| `README.md` | no |
| `CLAUDE.md`, `AGENTS.md`, `docs/spectra/changes/x/tasks.md` | no |
| `kotlin/gradle.properties` | no |
| `kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit/LKAIChatClient.kt`, `kotlin/README.md`, `README.md` | no |
| `docs/spectra/specs/cli-chat/spec.md`, `Sources/LKAICore/LKAIKitInfo.swift` | yes |
| `README.md`, `Sources/LKAICore/LKAIKitInfo.swift` | yes |
| `kotlin/gradle.properties`, `Sources/LKAICore/LKAIKitInfo.swift` | yes |
| `docs/README.md` | yes |
| `docs/adding-a-provider.md` | yes |
| `.github/workflows/ci.yml` | yes |
| `.github/workflows/kotlin.yml` | yes |

#### Scenario: Classify the file changed after the tag

- **GIVEN** the current version `0.1.0` has a tag and that tag has a release
- **AND** the only commit after the tag changes the file listed
- **WHEN** `release.sh` chooses the plan
- **THEN** the plan is the one listed

##### Example: changed file and plan

| File changed after the tag | Plan |
| -------------------------- | ---- |
| `docs/spectra/changes/x/tasks.md` | nothing to release |
| `docs/spectra/README.md` | nothing to release |
| `README.md` | nothing to release |
| `CLAUDE.md` | nothing to release |
| `AGENTS.md` | nothing to release |
| `kotlin/gradle.properties` | nothing to release |
| `kotlin/README.md` | nothing to release |
| `docs/README.md` | version bump |
| `Sources/README.md` | version bump |
| `docs/adding-a-provider.md` | version bump |

#### Scenario: Every pattern the workflow ignores is release-neutral to the script

- **GIVEN** a pattern in the `paths-ignore` list of `.github/workflows/release.yml`
- **AND** the current version has a tag that has a release
- **AND** every commit after the tag changes only files that match patterns in that list, and the last of those commits changes a file that matches the given pattern
- **WHEN** `release.sh` chooses the plan
- **THEN** the plan is nothing to release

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
