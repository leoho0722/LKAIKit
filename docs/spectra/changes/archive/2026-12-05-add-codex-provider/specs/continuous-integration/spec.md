## MODIFIED Requirements

### Requirement: Unit tests without real API keys

The CI job SHALL run `swift test` at the package root. It SHALL NOT define any environment variable whose name starts with `LKAI_` and ends with `_API_KEY`, SHALL NOT define `LKAI_CODEX_ACCESS_TOKEN`, and SHALL NOT reference any repository secret, so the tests that need a real API key or a real Codex access token are reported as skipped through their existing `.enabled(if:)` conditions. The job SHALL fail when `swift test` exits with a non-zero status.

#### Scenario: Run the unit tests on a pull request

- **GIVEN** a pull request whose code passes every test that does not need a real API key or a real Codex access token
- **WHEN** the CI job runs `swift test`
- **THEN** `swift test` exits with status 0
- **AND** every test whose `.enabled(if:)` condition reads an `LKAI_*_API_KEY` environment variable or `LKAI_CODEX_ACCESS_TOKEN` is reported as skipped
- **AND** the tests in `LKOpenAICodexClientLiveTests` are reported as skipped

#### Scenario: A unit test fails

- **GIVEN** a pull request that makes one test in `LKAICoreTests` fail
- **WHEN** the CI job runs `swift test`
- **THEN** the job fails
- **AND** the pull request shows the CI check as failed
