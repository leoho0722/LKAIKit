## MODIFIED Requirements

### Requirement: Kotlin release workflow

The repository SHALL provide a GitHub Actions workflow at `.github/workflows/kotlin-release.yml` that runs on a push to `main` that changes at least one Kotlin release-relevant file, as defined in "Kotlin release-relevant files", and on `workflow_dispatch` with the inputs `provider` and `model`, strings that default to empty, and `dry_run`, a boolean that defaults to `false`. The workflow SHALL have exactly two jobs, both on the GitHub-hosted runner labeled `xcode-27`:

1. `prepare` SHALL be granted only the `contents: read` and `id-token: write` permissions, SHALL obtain the credential of Anthropic as described in release-automation "Anthropic access token exchange" and not from an API key, SHALL check out the tip of `main` at the time the job starts with the full history and all tags, SHALL use the setup action with `uses: ./`, and SHALL run `.github/scripts/release/kotlin-release.sh prepare`.
2. `publish` SHALL depend on `prepare`, SHALL run only when `prepare` reports that there is a version to publish and then without waiting for anyone, SHALL use the environment `maven-central`, SHALL be granted only the `contents: write` and `actions: write` permissions, SHALL check out the tip of `main` at the time the job starts with the full history, all tags and the stored credentials, SHALL install JDK 17 and validate the Gradle wrapper, SHALL run `.github/scripts/release/kotlin-release.sh publish`, and SHALL stop after 90 minutes.

Runs that can publish SHALL share one concurrency group for the whole workflow, in which a newer run waits for the run in progress and does not cancel it; dry runs SHALL use a separate group. The workflow SHALL NOT use a concurrency group of the Swift release workflow. Third-party actions SHALL be pinned to full commit SHAs, and values from the `inputs`, `vars`, `secrets`, `needs` and `github` contexts SHALL reach the scripts only through `env`.

#### Scenario: Nothing to publish skips the publish job

- **GIVEN** a run whose `prepare` job reports that there is nothing to publish
- **WHEN** GitHub evaluates the `publish` job
- **THEN** the `publish` job is skipped and the run succeeds

#### Scenario: A dry run never reaches the publish job

- **GIVEN** a change to a Kotlin release-relevant file after the tag of the current version
- **WHEN** the owner starts the workflow with `dry_run` set to `true`
- **THEN** `prepare` prints the plan, the next version and the release notes
- **AND** the `publish` job is skipped

#### Scenario: A merge publishes without a manual step

- **GIVEN** a merge to `main` that changes a Kotlin release-relevant file
- **WHEN** the `prepare` job reports a version to publish
- **THEN** the `publish` job starts in the same run without an approval

#### Scenario: A push by the Kotlin release workflow itself

- **GIVEN** the `publish` job pushed a version commit and a tag with the repository's `GITHUB_TOKEN`
- **WHEN** GitHub evaluates the triggers of the Swift and the Kotlin release workflows
- **THEN** no new run of either workflow starts

#### Scenario: The Kotlin preparation exchanges a token for each attempt

- **GIVEN** a `version-bump` in GitHub Actions with the provider `anthropic`
- **WHEN** `kotlin-release.sh prepare` runs
- **THEN** it makes one exchange before each of its two `lkai` runs
- **AND** neither its stdout, nor its stderr apart from the `::add-mask::` lines, nor a job output contains a token

#### Scenario: The Kotlin preparation cannot exchange a token

- **GIVEN** a `version-bump` in GitHub Actions with the provider `anthropic`, and the exchange answers with status 401
- **WHEN** `kotlin-release.sh prepare` runs
- **THEN** it exits with status 1 without running `lkai` and without writing a job output
