# Working on SomaFuse

Read [.specify/memory/constitution.md](.specify/memory/constitution.md), [the plan](docs/specs/001-personal-alpha/plan.md), the linked issue and relevant domain guide before editing. Follow [CONTRIBUTING.md](CONTRIBUTING.md).

1. Pick an unblocked task. Start feature/<task>-<slug> from develop. Keep unrelated diffs out.
2. Add failing tests for the specified behavior first. Exercise denial, missing inputs and cancellation. Use synthetic fixtures only.
3. Keep domain and science modules independent of SwiftUI, vendor SDKs and storage. Preserve raw provenance. Document evidence and units for every equation change.
4. Update English and Spanish strings together. Check Dynamic Type, VoiceOver and reduced motion.
5. Run available tests from the [validation guide](docs/specs/001-personal-alpha/quickstart.md). Report skipped checks, especially physical tests. Never imply an unrun test passed.
6. Update affected specs and issue evidence. Avoid credentials, signing teams, health logs and personal screenshots. Do not install third-party hooks or run external scripts without reviewing them.

The `SomaFuse` scheme, local packages under `Packages/` and the `iOS CI` workflow exist. See [CI](docs/CI.md) for when hosted CI may be skipped after local verification. Physical signing, scale and HealthKit gates stay open until run on a device.

Spec Kit is configured for Codex and Claude in this repository. Use the existing feature pointer for the personal alpha and follow the linked issue for the task and branch. Keep the approved spec, plan and task list when using the implementation workflow.
