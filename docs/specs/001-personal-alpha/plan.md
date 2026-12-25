# Implementation plan · personal alpha

[Specification](spec.md) · [Tasks](tasks.md) · [Constitution](../../../.specify/memory/constitution.md)

Following [GitHub Spec Kit](https://github.com/github/spec-kit) constitution, specification, plan, tasks and analysis workflow. Planning artifacts live under docs/specs. Use feature/t001-ios-bootstrap for setup and a separate feature branch per subsequent task. Keep the feature directory stable.

## Technical context

Swift 6, SwiftUI and Swift Charts on iOS 26+, local SQLite via GRDB, Swift Testing for domain tests, XCTest and XCUITest for integration. CoreBluetooth and optional HealthKit are isolated. Python with NumPy, SciPy and pandas supports reproducible offline experiments. See [architecture](../../ARCHITECTURE.md).

## Delivery order

1. Prove signing and actual scale payloads early. In parallel build synthetic CI and local storage.
2. Deliver the first offline vertical slice through US1. Confirm the measurement before persistence. This is a checkpoint within V1.
3. Add the metric registry and Lab. Run HealthKit and export work against the stable observation contract. Start US5 deletion and portability as soon as US1 lands.
4. Complete US4 research and record negative outcomes if necessary. Run full accessibility, device and privacy checks before release. V2 remains separate.

## Constitution and coverage checks

| Principle | Evidence required |
|---|---|
| Control | US1, US3, US5 denial and reset tests |
| Evidence | US2 eligibility tests and US4 independent validation |
| Boundaries | T003 synthetic adapter and T018 spectroscopy fixtures |
| Equal access | T008 and T021 bilingual and accessibility review |
| Reproducibility | T002 CI and T016 numerical comparisons |

[Research decisions](research.md) · [Data model](data-model.md) · [Interfaces](contracts/interfaces.md) · [Validation scenarios](quickstart.md)

Planning review covers FR01–05 and SC01–04. The bootstrap is available through the [local build](quickstart.md#t001-local-build). Track runtime evidence and remaining device gates in [issue #1](https://github.com/NotFabianML/SomaFuse/issues/1).
