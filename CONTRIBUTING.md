# Contributing

Fork for noncommercial work. Read the [terms](LICENSE.md) before submitting original contributions under the same terms. Identify third-party code and its exact permissions.

## Simplified Gitflow

- main tracks published documentation and stable releases. develop integrates reviewed changes.
- Branch feature/t001-ios-bootstrap from develop for the first task. Use feature/tNNN-short-description for further tasks.
- Open a pull request into develop and link the task. Include reproduction steps, tests, privacy impact, localization and any redacted hardware evidence. Close the issue after integration and verification. Delete merged feature branches.
- Promote develop through a release PR into main after the [release checks](docs/RELEASE.md). Tag tested releases and sync main back to develop.

## Adding a device

Implement the [adapter contract](docs/specs/001-personal-alpha/contracts/interfaces.md) in an isolated directory. Declare inputs and limitations, document protocol sources, supply synthetic fixtures, and demonstrate cancellation and deduplication. Include negative tests for unsupported equations. No additional integrations are scheduled.

For suspected vulnerabilities or privacy leaks, use a private reporting channel if available. Keep public issues free of real health data.
