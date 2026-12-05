## MODIFIED Requirements

### Requirement: Release script test isolation

The tests in `.github/scripts/release/tests/`, run by `.github/scripts/release/tests/run-tests.sh`, SHALL replace `lkai`, `gh` and `swift` with test doubles and SHALL use temporary git repositories whose git configuration does not depend on the global or system git configuration of the machine. Before each test, `run-tests.sh` SHALL unset `GITHUB_ACTIONS`, `GITHUB_STEP_SUMMARY`, `GH_REPO`, `GH_TOKEN`, `LKAI_CODEX_ACCESS_TOKEN`, every variable whose name starts with `LKAI_RELEASE_`, and every variable whose name starts with `LKAI_` and ends with `_API_KEY`, so that a test sets each of them itself and the results are the same inside and outside GitHub Actions. The tests SHALL capture the output of the scripts under test, so that no line of it reaches the job log as a workflow command. They send no AI request, change no GitHub repository and do not build the package. `run-tests.sh` SHALL exit with status 0 when every test passes and with a non-zero status otherwise; the CI job that runs it is described in continuous-integration "Release script tests in CI".

#### Scenario: Run the tests inside GitHub Actions

- **GIVEN** `GITHUB_ACTIONS` is `true` and `GITHUB_STEP_SUMMARY` names a file
- **WHEN** `run-tests.sh` runs
- **THEN** every test has the same result as when neither variable is set
- **AND** the file named by `GITHUB_STEP_SUMMARY` is unchanged
- **AND** no line of the output of `run-tests.sh` starts with `::`

#### Scenario: Clear the provider credentials before each test

- **GIVEN** `LKAI_OPENAI_API_KEY` and `LKAI_CODEX_ACCESS_TOKEN` are both set to `stale-value` in the shell that runs `run-tests.sh`
- **WHEN** a test function runs
- **THEN** neither `LKAI_OPENAI_API_KEY` nor `LKAI_CODEX_ACCESS_TOKEN` is set inside that test function
