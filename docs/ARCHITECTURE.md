# Architecture

Build a single native Swift 6 iPhone target with SwiftUI, Observation and Swift Charts. Use Swift Package Manager for module boundaries and GRDB over SQLite for explicit migrations. Start with local targets in one package if simpler.

| Boundary | Responsibility | Dependencies |
|---|---|---|
| Core | Units, provenance, capability descriptors, ports | Foundation |
| Devices | Foreground BLE, authorized HealthKit reads, weight writer, replay adapter | Core, platform frameworks |
| Science | Pure versioned equations, quality flags, comparisons | Core |
| Storage | Transactional sessions, migrations, exports | Core, GRDB |
| App | Composition root, feature view models, localizations | All through injected ports |

An actor owns each acquisition session. Bridge CoreBluetooth callbacks on one serial queue into a cancellable stream. Finish it on timeout, task cancellation or view exit. Keep database and numerical work away from the main actor. Publish immutable summaries to observable UI state.

Commit confirmed sessions and their observations in one transaction. Persist a deterministic calculation identity per session, input revision and model version. Recalculation appends a revision. An optional HealthKit write runs after local commit with a stable sync ID. A failed write never rolls back a local reading.

`Packages/Storage` implements `HealthStore` over a GRDB `DatabasePool` in a dedicated directory. Its async API runs off the main actor and GRDB serializes writes. Migrations are explicit and transactional. A failed or newer-than-known schema throws without altering history. Backup exclusion and, on physical iOS devices only, `completeUnlessOpen` file protection are applied to existing files before migrating and again inside each migration transaction before commit, so a protection failure rolls that migration back. The Simulator and macOS report `unavailableOnPlatform` for file protection but still require backup exclusion. Sessions, observations and estimate input lineage use real foreign keys, and an estimate input must belong to the estimate's session. Only confirmed sessions are stored. Saves are idempotent by session ID and observation source sample, and a conflicting resave is rejected. Profile revisions, sessions, observations and estimates are immutable. Erasing the store removes the database and its `-wal`, `-shm` and `-journal` sidecars.

Index history by metric and time. Request chart windows on demand. Downsample only for rendering. Profile on physical hardware before adopting Accelerate or custom drawing. Python reference scripts stay outside the app.

See the [data model](specs/001-personal-alpha/data-model.md) and [contracts](specs/001-personal-alpha/contracts/interfaces.md).
