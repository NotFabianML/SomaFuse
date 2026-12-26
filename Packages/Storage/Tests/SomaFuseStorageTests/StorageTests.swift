import Foundation
import GRDB
import SomaFuseCore
import Testing
@testable import SomaFuseStorage

private let instant = Date(timeIntervalSince1970: 1_700_000_000.123456)

private func id(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

private func ident(_ text: String) throws -> Identifier { try Identifier(text) }

private func tempDirectory() -> URL {
    FileManager.default.temporaryDirectory
        .appendingPathComponent("somafuse-storage-\(UUID().uuidString)", isDirectory: true)
        .appendingPathComponent("Health", isDirectory: true)
}

private func cleanup(_ directory: URL) {
    try? FileManager.default.removeItem(at: directory.deletingLastPathComponent())
}

private func session(_ n: Int, state: SessionState = .confirmed, clock: DeviceClock? = nil) throws -> Session {
    Session(id: id(n), time: try CaptureTime(instant: instant, utcOffsetSeconds: -18_000, deviceClock: clock), state: state)
}

private func observation(
    _ n: Int,
    session sessionNumber: Int,
    metric: Metric = .weight,
    value: ObservationValue? = nil,
    unit: SomaFuseCore.MeasurementUnit = .pound,
    origin: Origin = .measured,
    sample: String? = nil
) throws -> Observation {
    try Observation(
        id: id(n),
        sessionID: id(sessionNumber),
        metric: metric,
        origin: origin,
        input: try value ?? .scalar(Scalar(150.5)),
        inputUnit: unit,
        source: Source(provider: ident("synthetic"), key: ident("scale-1"), acquiredAt: instant, sampleID: sample.map { try Identifier($0) })
    )
}

private func capabilities() throws -> CapabilityDescriptor {
    try CapabilityDescriptor(
        metrics: [MetricSupport(metric: .weight, units: [.kilogram, .pound])],
        acquisitionMode: .known(.liveStream),
        electrodePath: .unknown,
        frequencies: .known(Frequencies([50_000, 5_000])),
        impedanceComponents: .known([.resistance, .magnitude])
    )
}

private func estimate(
    session sessionNumber: Int,
    observations: [Int],
    profile: ProfileRevisionID? = nil,
    version: String = "1",
    value: Double = 68.3,
    assumptions: [String]? = nil
) throws -> Estimate {
    try Estimate(
        sessionID: id(sessionNumber),
        model: ModelIdentity(identifier: ident("synthetic-bmi"), version: ident(version)),
        metric: .bodyMassIndex,
        inputs: EstimateInputs(observationIDs: observations.map(id), profileRevision: profile, capabilities: capabilities()),
        outcome: .available(Quantity(value: Scalar(value), unit: .kilogramPerSquareMeter)),
        assumptions: assumptions
    )
}

private func count(_ store: HealthStore, _ table: String) async throws -> Int {
    try await store.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM \(table)") ?? -1 }
}

private func backupExcluded(_ url: URL) throws -> Bool {
    try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true
}

private struct DenyingSecurity: FileSecurity {
    var enforcement: FileProtectionEnforcement { .enforced }
    func prepareDirectory(_ url: URL) throws { throw StorageError.protectionFailed }
    func secure(_ url: URL) throws { throw StorageError.protectionFailed }
    func verify(_ url: URL) throws { throw StorageError.protectionFailed }
}

private struct LateFailingSecurity: FileSecurity {
    let inner = SystemFileSecurity()
    var enforcement: FileProtectionEnforcement { .enforced }
    func prepareDirectory(_ url: URL) throws { try inner.prepareDirectory(url) }
    func secure(_ url: URL) throws { throw StorageError.backupExclusionFailed }
    func verify(_ url: URL) throws { try inner.verify(url) }
}

private struct MarkerFailingSecurity: FileSecurity {
    let inner = SystemFileSecurity()
    let marker: URL
    var enforcement: FileProtectionEnforcement { inner.enforcement }
    func prepareDirectory(_ url: URL) throws { try inner.prepareDirectory(url) }
    func secure(_ url: URL) throws {
        if FileManager.default.fileExists(atPath: marker.path) { throw StorageError.protectionFailed }
        try inner.secure(url)
    }
    func verify(_ url: URL) throws { try inner.verify(url) }
}

@Suite struct MigrationTests {
    @Test func freshStoreAppliesSchemaWithForeignKeys() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let applied = try await store.read { try String.fetchAll($0, sql: "SELECT identifier FROM grdb_migrations ORDER BY identifier") }
        #expect(applied == ["v1-local-history", "v2-profile-birth-date-sex", "v3-estimate-assumptions"])
        let enforced = try await store.read { try Int.fetchOne($0, sql: "PRAGMA foreign_keys") }
        #expect(enforced == 1)
        let secureDelete = try await store.read { try Int.fetchOne($0, sql: "PRAGMA secure_delete") }
        #expect(secureDelete == 1)
        let violations = try await store.read { try Row.fetchAll($0, sql: "PRAGMA foreign_key_check").count }
        #expect(violations == 0)
        try store.close()
    }

    @Test func foreignKeysRejectOrphans() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        await #expect(throws: (any Error).self) {
            try await store.write {
                try $0.execute(
                    sql: """
                    INSERT INTO observation (id, session_id, metric, origin, input_kind, input_scalar, input_unit, source_provider, source_key, source_acquired_at)
                    VALUES ('x', 'missing', 'weight', 'measured', 'scalar', 1.0, 'kilogram', 'p', 'k', 0)
                    """
                )
            }
        }
        try store.close()
    }

    @Test func laterMigrationKeepsExistingHistory() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let first = try await HealthStore.open(directory: directory)
        _ = try await first.saveConfirmed(session(1), observations: [observation(1, session: 1)])
        try first.close()

        let addition = Migration(id: "v3-test-addition") { db in
            try db.execute(sql: "CREATE TABLE test_addition (id INTEGER PRIMARY KEY) STRICT")
        }
        let second = try await HealthStore.open(directory: directory, security: SystemFileSecurity(), migrations: Schema.migrations + [addition])
        let stored = try await second.session(id: id(1))
        #expect(stored?.observations.count == 1)
        let applied = try await second.read { try String.fetchAll($0, sql: "SELECT identifier FROM grdb_migrations ORDER BY identifier") }
        #expect(applied == ["v1-local-history", "v2-profile-birth-date-sex", "v3-estimate-assumptions", "v3-test-addition"])
        try second.close()
    }

    @Test func failedMigrationRollsBackAndKeepsHistory() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let first = try await HealthStore.open(directory: directory)
        _ = try await first.saveConfirmed(session(1), observations: [observation(1, session: 1)])
        try first.close()

        let failing = Migration(id: "v2-failing") { db in
            try db.execute(sql: "CREATE TABLE half_done (id INTEGER PRIMARY KEY) STRICT")
            try db.execute(sql: "DROP TABLE estimate_input")
            throw StorageError.migrationFailed
        }
        await #expect(throws: StorageError.migrationFailed) {
            _ = try await HealthStore.open(directory: directory, security: SystemFileSecurity(), migrations: Schema.migrations + [failing])
        }

        let reopened = try await HealthStore.open(directory: directory)
        let stored = try await reopened.session(id: id(1))
        #expect(stored?.observations.count == 1)
        let tables = try await reopened.read { try String.fetchAll($0, sql: "SELECT name FROM sqlite_master WHERE name IN ('half_done', 'estimate_input')") }
        #expect(tables == ["estimate_input"])
        try reopened.close()
    }

    @Test func newerSchemaFailsClosedWithoutChanges() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let addition = Migration(id: "v2-from-newer-app") { try $0.execute(sql: "CREATE TABLE newer (id INTEGER PRIMARY KEY) STRICT") }
        let newer = try await HealthStore.open(directory: directory, security: SystemFileSecurity(), migrations: Schema.migrations + [addition])
        _ = try await newer.saveConfirmed(session(1), observations: [observation(1, session: 1)])
        try newer.close()

        await #expect(throws: StorageError.newerSchema) {
            _ = try await HealthStore.open(directory: directory)
        }
        let back = try await HealthStore.open(directory: directory, security: SystemFileSecurity(), migrations: Schema.migrations + [addition])
        #expect(try await back.session(id: id(1)) != nil)
        try back.close()
    }
}

@Suite struct HistoryTests {
    @Test func confirmedSessionSurvivesRelaunchWithUnitsAndLineage() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let revision = ProfileRevisionID(id(90))
        let profile = Profile(revision: revision, createdAt: instant, inputs: try ProfileInputs(heightCentimeters: 172.5))
        let clock = DeviceClock(instant: instant.addingTimeInterval(3), status: .suspect)
        let stored = try session(1, clock: clock)
        let weight = try observation(1, session: 1, unit: .pound, sample: "a")
        let resistance = try observation(2, session: 1, metric: .resistance, value: .interval(Interval(lower: Scalar(480), upper: Scalar(490))), unit: .ohm, origin: .imported(.estimated), sample: "b")
        let missing = try observation(3, session: 1, metric: .reactance, value: .missing(.notReported), unit: .ohm, origin: .manual)
        let result = try estimate(session: 1, observations: [1, 2], profile: revision)

        let store = try await HealthStore.open(directory: directory)
        try await store.saveProfile(profile)
        let outcome = try await store.saveConfirmed(stored, observations: [weight, resistance, missing], estimates: [result])
        #expect(outcome == .inserted)
        try store.close()

        let relaunched = try await HealthStore.open(directory: directory)
        let loaded = try #require(try await relaunched.session(id: id(1)))
        #expect(loaded.session == stored)
        #expect(Set(loaded.observations) == [weight, resistance, missing])
        #expect(loaded.estimates == [result])
        #expect(loaded.observations.first { $0.id == id(1) }?.value == .scalar(try Scalar(150.5 * 0.45359237)))
        #expect(loaded.observations.first { $0.id == id(3) }?.value == .missing(.notReported))
        #expect(try await relaunched.activeProfile() == profile)
        #expect(try await relaunched.recentSessions(limit: 5).map(\.session.id) == [id(1)])
        try relaunched.close()
    }

    @Test func onlyConfirmedSessionsAreStored() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        for state in [SessionState.candidate, .stable, .timedOut, .cancelled, .failed, .scanning, .idle] {
            await #expect(throws: StorageError.sessionNotConfirmed) {
                _ = try await store.saveConfirmed(session(1, state: state), observations: [observation(1, session: 1)])
            }
        }
        await #expect(throws: StorageError.noObservations) {
            _ = try await store.saveConfirmed(session(1), observations: [])
        }
        await #expect(throws: StorageError.observationSessionMismatch) {
            _ = try await store.saveConfirmed(session(1), observations: [observation(1, session: 2)])
        }
        #expect(try await count(store, "session") == 0)
        try store.close()
    }

    @Test func repeatedSaveIsIdempotentAndConflictsAreRejected() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let weight = try observation(1, session: 1, sample: "a")
        let result = try estimate(session: 1, observations: [1])
        #expect(try await store.saveConfirmed(session(1), observations: [weight], estimates: [result]) == .inserted)
        #expect(try await store.saveConfirmed(session(1), observations: [weight], estimates: [result]) == .alreadyStored)
        #expect(try await count(store, "observation") == 1)
        #expect(try await count(store, "estimate") == 1)
        #expect(try await count(store, "estimate_input") == 1)

        let changed = try observation(1, session: 1, value: .scalar(Scalar(99)), sample: "a")
        await #expect(throws: StorageError.conflict) {
            _ = try await store.saveConfirmed(session(1), observations: [changed])
        }
        let different = try estimate(session: 1, observations: [1], value: 12)
        await #expect(throws: StorageError.conflict) {
            try await store.append(estimates: [different])
        }
        let loaded = try await store.session(id: id(1))
        #expect(loaded?.observations == [weight])
        #expect(loaded?.estimates == [result])
        try store.close()
    }

    @Test func estimateAssumptionsRoundTripAndLegacyRowsReadAsNotRecorded() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let recorded = try estimate(session: 1, observations: [1], assumptions: ["Assumed input"])
        let legacy = try estimate(session: 2, observations: [2])
        _ = try await store.saveConfirmed(session(1), observations: [observation(1, session: 1)], estimates: [recorded])
        _ = try await store.saveConfirmed(session(2), observations: [observation(2, session: 2)], estimates: [legacy])
        try await store.write { try $0.execute(sql: "DROP TRIGGER estimate_immutable") }
        try await store.write { try $0.execute(sql: "UPDATE estimate SET assumptions_json = NULL WHERE session_id = ?", arguments: [id(2).uuidString]) }
        #expect(try await store.session(id: id(1))?.estimates.first?.assumptions == ["Assumed input"])
        #expect(try await store.session(id: id(2))?.estimates.first?.assumptions == nil)
        try store.close()
    }

    @Test func concurrentDuplicateSavesInsertExactlyOnce() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let stored = try session(1)
        let weight = try observation(1, session: 1, sample: "a")
        let outcomes = try await withThrowingTaskGroup(of: SaveOutcome.self) { group in
            for _ in 0..<8 { group.addTask { try await store.saveConfirmed(stored, observations: [weight]) } }
            return try await group.reduce(into: [SaveOutcome]()) { $0.append($1) }
        }
        #expect(outcomes.filter { $0 == .inserted }.count == 1)
        #expect(outcomes.filter { $0 == .alreadyStored }.count == 7)
        #expect(try await count(store, "session") == 1)
        try store.close()
    }

    @Test func failedTransactionLeavesNothingBehind() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        _ = try await store.saveConfirmed(session(1), observations: [observation(1, session: 1, sample: "a")])

        await #expect(throws: StorageError.duplicateSourceSample) {
            _ = try await store.saveConfirmed(
                session(2),
                observations: [observation(2, session: 2, metric: .reactance, value: .scalar(Scalar(5)), unit: .ohm, sample: "fresh"), observation(3, session: 2, sample: "a")]
            )
        }
        await #expect(throws: StorageError.missingReference) {
            _ = try await store.saveConfirmed(
                session(3),
                observations: [observation(4, session: 3)],
                estimates: [estimate(session: 3, observations: [4], profile: ProfileRevisionID(id(777)))]
            )
        }
        await #expect(throws: StorageError.missingReference) {
            _ = try await store.saveConfirmed(
                session(4),
                observations: [observation(5, session: 4)],
                estimates: [estimate(session: 4, observations: [1])]
            )
        }
        #expect(try await count(store, "session") == 1)
        #expect(try await count(store, "observation") == 1)
        #expect(try await count(store, "estimate") == 0)
        try store.close()
    }

    @Test func profileRevisionsAndMeasurementsAreNeverOverwritten() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let first = Profile(revision: ProfileRevisionID(id(91)), createdAt: instant, inputs: try ProfileInputs(heightCentimeters: 170))
        let second = Profile(revision: ProfileRevisionID(id(92)), createdAt: instant.addingTimeInterval(60), inputs: try ProfileInputs())
        try await store.saveProfile(first)
        try await store.saveProfile(first)
        try await store.saveProfile(second)
        #expect(try await store.activeProfile() == second)
        #expect(try await store.profileRevision(first.revision) == first)
        #expect(try await count(store, "profile_revision") == 2)

        let altered = Profile(revision: first.revision, createdAt: instant, inputs: try ProfileInputs(heightCentimeters: 180))
        await #expect(throws: StorageError.conflict) { try await store.saveProfile(altered) }
        #expect(try await store.profileRevision(first.revision) == first)

        _ = try await store.saveConfirmed(session(1), observations: [observation(1, session: 1)], estimates: [estimate(session: 1, observations: [1])])
        for statement in [
            "UPDATE profile_revision SET height_centimeters = 1",
            "UPDATE session SET captured_at = 0",
            "UPDATE observation SET input_scalar = 0",
            "DELETE FROM observation"
        ] {
            await #expect(throws: (any Error).self) { try await store.write { try $0.execute(sql: statement) } }
        }
        #expect(try await store.session(id: id(1))?.observations == [try observation(1, session: 1)])
        try store.close()
    }

    @Test func sameSourceSampleIsRejectedAcrossSessions() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        _ = try await store.saveConfirmed(session(1), observations: [observation(1, session: 1, sample: "a")])
        await #expect(throws: StorageError.duplicateSourceSample) {
            _ = try await store.saveConfirmed(session(2), observations: [observation(2, session: 2, sample: "a")])
        }
        _ = try await store.saveConfirmed(session(3), observations: [observation(3, session: 3, sample: nil), observation(4, session: 3, metric: .resistance, unit: .ohm, sample: nil)])
        try store.close()
    }

    @Test func deletingSessionAndProfileRemovesDependentResults() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let revision = ProfileRevisionID(id(90))
        try await store.saveProfile(Profile(revision: revision, createdAt: instant, inputs: try ProfileInputs(heightCentimeters: 170)))
        _ = try await store.saveConfirmed(session(1), observations: [observation(1, session: 1)], estimates: [estimate(session: 1, observations: [1], profile: revision)])
        _ = try await store.saveConfirmed(session(2), observations: [observation(2, session: 2)], estimates: [estimate(session: 2, observations: [2])])

        try await store.deleteProfile()
        #expect(try await store.activeProfile() == nil)
        #expect(try await count(store, "profile_revision") == 0)
        #expect(try await store.session(id: id(1))?.estimates.isEmpty == true)
        #expect(try await store.session(id: id(2))?.estimates.count == 1)

        #expect(try await store.deleteSession(id: id(2)) == true)
        #expect(try await store.deleteSession(id: id(2)) == false)
        #expect(try await count(store, "observation") == 1)
        #expect(try await count(store, "estimate") == 0)
        #expect(try await count(store, "estimate_input") == 0)
        let violations = try await store.read { try Row.fetchAll($0, sql: "PRAGMA foreign_key_check").count }
        #expect(violations == 0)
        try store.close()
    }

    @Test func instantsKeepFullPrecision() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        _ = try await store.saveConfirmed(session(1), observations: [observation(1, session: 1)])
        #expect(try await store.session(id: id(1))?.session.time.instant == instant)
        try store.close()
    }
}

@Suite struct ProtectionTests {
    @Test func directoryDatabaseAndSidecarsAreExcludedFromBackup() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        _ = try await store.saveConfirmed(session(1), observations: [observation(1, session: 1)])
        let names = ["health.sqlite", "health.sqlite-wal", "health.sqlite-shm"]
        for name in names {
            let url = directory.appendingPathComponent(name)
            #expect(FileManager.default.fileExists(atPath: url.path))
            #expect(try backupExcluded(url))
        }
        #expect(try backupExcluded(directory))
        _ = try await store.verifyProtection()
        try store.close()
    }

    @Test func setupFailureFailsClosedWithoutCreatingData() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        await #expect(throws: StorageError.protectionFailed) {
            _ = try await HealthStore.open(directory: directory, security: DenyingSecurity(), migrations: Schema.migrations)
        }
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent("health.sqlite").path))
    }

    @Test func lateProtectionFailureKeepsExistingHistory() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let first = try await HealthStore.open(directory: directory)
        _ = try await first.saveConfirmed(session(1), observations: [observation(1, session: 1)])
        try first.close()

        await #expect(throws: StorageError.backupExclusionFailed) {
            _ = try await HealthStore.open(directory: directory, security: LateFailingSecurity(), migrations: Schema.migrations)
        }
        let again = try await HealthStore.open(directory: directory)
        #expect(try await again.session(id: id(1)) != nil)
        try again.close()
    }

    @Test func protectionFailureInsideMigrationRollsItBackAndKeepsOlderHistory() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let first = try await HealthStore.open(directory: directory)
        _ = try await first.saveConfirmed(session(1), observations: [observation(1, session: 1)])
        try first.close()

        let marker = directory.appendingPathComponent("protection-marker")
        let addition = Migration(id: "v2-late-protection") { db in
            try Data().write(to: marker)
            try db.execute(sql: "CREATE TABLE late_addition (id INTEGER PRIMARY KEY) STRICT")
        }
        await #expect(throws: StorageError.protectionFailed) {
            _ = try await HealthStore.open(
                directory: directory,
                security: MarkerFailingSecurity(marker: marker),
                migrations: Schema.migrations + [addition]
            )
        }
        try FileManager.default.removeItem(at: marker)

        let again = try await HealthStore.open(directory: directory)
        let applied = try await again.read { try String.fetchAll($0, sql: "SELECT identifier FROM grdb_migrations ORDER BY identifier") }
        let tables = try await again.read { try String.fetchAll($0, sql: "SELECT name FROM sqlite_master WHERE name = 'late_addition'") }
        #expect(applied == ["v1-local-history", "v2-profile-birth-date-sex", "v3-estimate-assumptions"])
        #expect(tables.isEmpty)
        #expect(try await again.session(id: id(1)) != nil)
        try again.close()
    }

    @Test func enforcementReflectsPhysicalDeviceVersusOtherPlatforms() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let enforcement = try await store.verifyProtection()
        #if os(iOS) && !targetEnvironment(simulator)
        #expect(enforcement == .enforced)
        #else
        #expect(enforcement == .unavailableOnPlatform)
        #endif
        try store.close()
    }

    @Test func fileInPlaceOfDirectoryFailsClosed() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        try FileManager.default.createDirectory(at: directory.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: directory)
        await #expect(throws: StorageError.self) {
            _ = try await HealthStore.open(directory: directory)
        }
    }
}

@Suite struct DeletionTests {
    @Test func eraseAllRemovesDatabaseAndEverySidecar() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        _ = try await store.saveConfirmed(session(1), observations: [observation(1, session: 1)])
        let journal = directory.appendingPathComponent("health.sqlite-journal")
        try Data([1]).write(to: journal)
        for name in ["health.sqlite", "health.sqlite-wal", "health.sqlite-shm", "health.sqlite-journal"] {
            #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path))
        }

        try await store.eraseAll()

        #expect(!FileManager.default.fileExists(atPath: directory.path))
        await #expect(throws: (any Error).self) { _ = try await store.session(id: id(1)) }
        let fresh = try await HealthStore.open(directory: directory)
        #expect(try await fresh.recentSessions(limit: 10).isEmpty)
        try fresh.close()
    }

    @Test func eraseAllKeepsForeignFilesInTheDirectory() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let foreign = directory.appendingPathComponent("unrelated.txt")
        try Data([1]).write(to: foreign)
        try await store.eraseAll()
        #expect(FileManager.default.fileExists(atPath: foreign.path))
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent("health.sqlite").path))
    }
}

private func exportFiles(_ directory: URL) -> [URL] {
    let exports = directory.appendingPathComponent("Exports")
    return (try? FileManager.default.contentsOfDirectory(at: exports, includingPropertiesForKeys: nil)) ?? []
}

private func seededStore(_ directory: URL, provider: String = "synthetic") async throws -> (HealthStore, Profile) {
    let store = try await HealthStore.open(directory: directory)
    let profile = Profile(revision: ProfileRevisionID(id(90)), createdAt: instant, inputs: try ProfileInputs(heightCentimeters: 170))
    try await store.saveProfile(profile)
    let reactance = try observation(2, session: 1, metric: .reactance, value: .scalar(Scalar(-3.25)), unit: .ohm)
    let weight = try Observation(
        id: id(1), sessionID: id(1), metric: .weight, origin: .measured,
        input: .scalar(Scalar(150.5)), inputUnit: .pound,
        source: Source(provider: ident(provider), key: ident("scale-1"), acquiredAt: instant, sampleID: nil)
    )
    let missing = try observation(3, session: 1, metric: .phaseAngle, value: .missing(.notMeasured), unit: .degree)
    let bmi = try estimate(session: 1, observations: [1], profile: profile.revision)
    _ = try await store.saveConfirmed(session(1), observations: [weight, reactance, missing], estimates: [bmi])
    return (store, profile)
}

@Suite struct PortableExportTests {
    @Test func jsonV1RoundTripsWithReferentialIntegrity() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let (store, profile) = try await seededStore(directory)
        let stored = try #require(try await store.session(id: id(1)))

        let file = try await store.export(.json, selection: ExportSelection(includeEstimates: true))
        let document = try PortableDocument.decode(Data(contentsOf: file))

        #expect(document.schemaVersion == 1)
        #expect(document.sessions == [stored.session])
        #expect(Set(document.observations) == Set(stored.observations))
        #expect(document.estimates == stored.estimates)
        #expect(document.profileRevisions == [profile])

        let withoutEstimates = try await store.export(.json, selection: ExportSelection())
        let minimal = try PortableDocument.decode(Data(contentsOf: withoutEstimates))
        #expect(minimal.estimates.isEmpty && minimal.profileRevisions.isEmpty)

        let broken = try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "\"schemaVersion\" : 1", with: "\"schemaVersion\" : 2")
        #expect(throws: StorageError.unsupportedExportVersion) { _ = try PortableDocument.decode(Data(broken.utf8)) }
        #expect(throws: StorageError.missingReference) {
            _ = try PortableDocument(sessions: [], observations: stored.observations, profileRevisions: [], estimates: [])
        }
    }

    @Test func profileBirthDateAndSexPersistEncodeAsIsoDateAndErase() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let birth = Date(timeIntervalSince1970: 631_152_000)
        let inputs = try ProfileInputs(heightCentimeters: 170, birthDate: birth, sex: .male, now: instant)
        let profile = Profile(revision: ProfileRevisionID(id(95)), createdAt: instant, inputs: inputs)
        try await store.saveProfile(profile)
        #expect(try await store.activeProfile() == profile)

        let text = String(decoding: try JSONEncoder().encode(profile), as: UTF8.self)
        #expect(text.contains(#""birthDate":"1990-01-01""#) && text.contains(#""sex":"male""#))

        try await store.deleteProfile()
        #expect(try await store.activeProfile() == nil)
        #expect(try await count(store, "profile_revision") == 0)
    }

    @Test func csvV1HeaderTimestampsQuotingFormulaProtectionAndBlanks() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let (store, _) = try await seededStore(directory, provider: "=SUM(1,2)\"x\"")

        let file = try await store.export(.csv, selection: ExportSelection(includeEstimates: true))
        let text = try String(contentsOf: file, encoding: .utf8)
        let lines = text.components(separatedBy: "\r\n")

        #expect(lines[0] == "session_id,captured_at,metric,value,value_lower,value_upper,unit,origin,source,model_version,unavailable_reason")
        #expect(text.hasSuffix("\r\n"))
        #expect(text.contains("2023-11-14T17:13:20-05:00"))
        #expect(text.contains(",weight,68.2"))
        #expect(text.contains("\"'=SUM(1,2)\"\"x\"\"\""))
        #expect(text.contains(",reactance,-3.25,,,ohm,"))
        #expect(lines.contains { $0.contains(",phaseAngle,,,,degree,measured,") && $0.hasSuffix(",,notMeasured") })
        #expect(lines.contains { $0.contains(",bodyMassIndex,68.3,") && $0.contains("synthetic-bmi@1") })
        #expect(!text.contains("scale-1"))
        #expect(PortableExport.protectedFromFormula("\tx") == "'\tx")
        #expect(PortableExport.protectedFromFormula("@a") == "'@a")
        #expect(PortableExport.quoted("a\nb") == "\"a\nb\"")
    }

    @Test func csvKeepsIntervalBoundsInNumericColumns() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let store = try await HealthStore.open(directory: directory)
        let band = try observation(1, session: 1, metric: .resistance, value: .interval(Interval(lower: Scalar(-480.5), upper: Scalar(490))), unit: .ohm)
        _ = try await store.saveConfirmed(session(1), observations: [band])

        let file = try await store.export(.csv, selection: ExportSelection())
        let text = try String(contentsOf: file, encoding: .utf8)

        #expect(text.contains(",resistance,,-480.5,490.0,ohm,"))
        #expect(text.contains(",interval\r\n"))
    }

    @Test func exportWrittenAfterEraseLeavesNoFiles() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let (store, _) = try await seededStore(directory)

        try await store.eraseAll()

        #expect(throws: StorageError.exportFailed) { _ = try store.writeExport(Data([1]), fileExtension: "csv") }
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent("Exports").path))
        #expect(exportFiles(directory).isEmpty)
    }

    @Test func cancelledExportLeavesNoPartialFile() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let (store, _) = try await seededStore(directory)

        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await store.export(.csv, selection: ExportSelection())
        }
        await #expect(throws: (any Error).self) { _ = try await task.value }

        #expect(exportFiles(directory).isEmpty)
    }

    @Test func purgeRemovesLeftoverExportsAndEraseAllRemovesExportDirectory() async throws {
        let directory = tempDirectory()
        defer { cleanup(directory) }
        let (store, _) = try await seededStore(directory)
        let exported = try await store.export(.json, selection: ExportSelection())
        #expect(try backupExcluded(exported))
        #expect(try backupExcluded(exported.deletingLastPathComponent()))

        try store.purgeTemporaryExports()
        #expect(!FileManager.default.fileExists(atPath: exported.path))
        try store.purgeTemporaryExports()

        _ = try await store.export(.csv, selection: ExportSelection())
        #expect(exportFiles(directory).count == 1)
        try await store.eraseAll()
        #expect(!FileManager.default.fileExists(atPath: directory.path))
    }
}
