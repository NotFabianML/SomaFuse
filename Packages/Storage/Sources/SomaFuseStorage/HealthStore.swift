import Foundation
import GRDB
import Synchronization
import SomaFuseCore

public enum SaveOutcome: Hashable, Sendable {
    case inserted
    case alreadyStored
}

public struct StoredSession: Hashable, Sendable {
    public let session: Session
    public let observations: [Observation]
    public let estimates: [Estimate]
}

public final class HealthStore: Sendable {
    static let databaseName = "health.sqlite"
    static let exportDirectoryName = "Exports"
    static let sidecarSuffixes = ["-wal", "-shm", "-journal"]

    private let pool: DatabasePool
    private let directory: URL
    private let security: any FileSecurity
    private let erased = Mutex(false)

    private init(pool: DatabasePool, directory: URL, security: any FileSecurity) {
        self.pool = pool
        self.directory = directory
        self.security = security
    }

    public static func open(directory: URL) async throws -> HealthStore {
        try await open(directory: directory, security: SystemFileSecurity(), migrations: Schema.migrations)
    }

    static func open(directory: URL, security: any FileSecurity, migrations: [Migration]) async throws -> HealthStore {
        try security.prepareDirectory(directory)
        var configuration = Configuration()
        configuration.label = "SomaFuse.HealthStore"
        configuration.prepareDatabase { try $0.execute(sql: "PRAGMA secure_delete = ON") }
        let pool: DatabasePool
        do {
            pool = try DatabasePool(path: directory.appendingPathComponent(databaseName).path, configuration: configuration)
        } catch {
            throw StorageError.openFailed
        }
        let store = HealthStore(pool: pool, directory: directory, security: security)
        do {
            try store.secureFiles()
            try store.migrate(migrations)
            try store.secureFiles()
        } catch {
            try? pool.close()
            throw error
        }
        return store
    }

    private func migrate(_ migrations: [Migration]) throws {
        let migrator = Schema.migrator(migrations.map { migration in
            Migration(id: migration.id) { db in
                try migration.run(db)
                try self.secureFiles()
            }
        })
        do {
            let superseded = try pool.read { try migrator.hasBeenSuperseded($0) }
            guard !superseded else { throw StorageError.newerSchema }
            try migrator.migrate(pool)
        } catch let error as StorageError {
            throw error
        } catch {
            throw StorageError.migrationFailed
        }
    }

    private func existingFiles() -> [URL] {
        let database = directory.appendingPathComponent(Self.databaseName)
        let candidates = [database] + Self.sidecarSuffixes.map { URL(fileURLWithPath: database.path + $0) }
        return candidates.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func secureFiles() throws {
        let files = existingFiles()
        for file in files { try security.secure(file) }
        for file in files { try security.verify(file) }
    }

    public func verifyProtection() async throws -> FileProtectionEnforcement {
        try security.verify(directory)
        for file in existingFiles() { try security.verify(file) }
        return security.enforcement
    }

    public func close() throws {
        do {
            try pool.close()
        } catch {
            throw StorageError.databaseFailure
        }
    }

    public func eraseAll() async throws {
        erased.withLock { $0 = true }
        let manager = FileManager.default
        let database = directory.appendingPathComponent(Self.databaseName)
        var failed = false
        do { try removeExportDirectory() } catch { failed = true }
        do { try pool.close() } catch { failed = true }
        do {
            for file in [database] + Self.sidecarSuffixes.map({ URL(fileURLWithPath: database.path + $0) })
            where manager.fileExists(atPath: file.path) {
                try manager.removeItem(at: file)
            }
            try removeExportDirectory()
            if try manager.contentsOfDirectory(atPath: directory.path).isEmpty {
                try manager.removeItem(at: directory)
            }
        } catch {
            failed = true
        }
        if failed { throw StorageError.deletionFailed }
    }

    static func map(_ error: any Error) -> StorageError {
        if let error = error as? StorageError { return error }
        if let error = error as? DatabaseError, error.resultCode == .SQLITE_CONSTRAINT {
            return error.extendedResultCode == .SQLITE_CONSTRAINT_FOREIGNKEY ? .missingReference : .constraintViolation
        }
        return .databaseFailure
    }

    func write<T: Sendable>(_ updates: @Sendable (Database) throws -> T) async throws -> T {
        do {
            return try await pool.write(updates)
        } catch {
            throw Self.map(error)
        }
    }

    func read<T: Sendable>(_ query: @Sendable (Database) throws -> T) async throws -> T {
        do {
            return try await pool.read(query)
        } catch {
            throw Self.map(error)
        }
    }
}

extension HealthStore {
    public func saveProfile(_ profile: Profile) async throws {
        try await write { try Records.insert(profile, $0) }
    }

    public func activeProfile() async throws -> Profile? {
        try await read { try Records.activeProfile($0) }
    }

    public func profileRevision(_ revision: ProfileRevisionID) async throws -> Profile? {
        try await read { try Records.profile($0, revision: revision) }
    }

    public func saveConfirmed(
        _ session: Session,
        observations: [Observation],
        estimates: [Estimate] = []
    ) async throws -> SaveOutcome {
        guard session.state == .confirmed else { throw StorageError.sessionNotConfirmed }
        guard !observations.isEmpty else { throw StorageError.noObservations }
        guard observations.allSatisfy({ $0.sessionID == session.id }), estimates.allSatisfy({ $0.sessionID == session.id }) else {
            throw StorageError.observationSessionMismatch
        }
        guard Set(observations.map(\.id)).count == observations.count else { throw StorageError.duplicateObservation }
        return try await write { db in
            let outcome = try Records.insert(session, observations: observations, db)
            for estimate in estimates { try Records.insert(estimate, db) }
            return outcome
        }
    }

    public func append(estimates: [Estimate]) async throws {
        try await write { db in
            for estimate in estimates { try Records.insert(estimate, db) }
        }
    }

    public func session(id: UUID) async throws -> StoredSession? {
        try await read { try Records.stored($0, sessionID: id) }
    }

    public func recentSessions(limit: Int) async throws -> [StoredSession] {
        try await read { db in
            let ids = try String.fetchAll(
                db,
                sql: "SELECT id FROM session ORDER BY captured_at DESC, id LIMIT ?",
                arguments: [max(limit, 0)]
            )
            return try ids.compactMap { text in
                guard let id = UUID(uuidString: text) else { throw StorageError.corruptRecord }
                return try Records.stored(db, sessionID: id)
            }
        }
    }

    public func deleteSession(id: UUID) async throws -> Bool {
        let deleted = try await write { try Records.deleteSession($0, id: id) }
        await truncateLog()
        return deleted
    }

    public func deleteProfile() async throws {
        try await write { try Records.deleteProfile($0) }
        await truncateLog()
    }

    private var exportDirectory: URL {
        directory.appendingPathComponent(Self.exportDirectoryName, isDirectory: true)
    }

    private func removeExportDirectory() throws {
        guard FileManager.default.fileExists(atPath: exportDirectory.path) else { return }
        try FileManager.default.removeItem(at: exportDirectory)
    }

    public func purgeTemporaryExports() throws {
        do {
            try removeExportDirectory()
        } catch {
            throw StorageError.deletionFailed
        }
    }

    public func export(_ format: ExportFormat, selection: ExportSelection) async throws -> URL {
        let snapshot = try await read { db in
            let ids = try String.fetchAll(db, sql: "SELECT id FROM session ORDER BY captured_at, id")
            let sessions = try ids.compactMap { text -> StoredSession? in
                guard let id = UUID(uuidString: text) else { throw StorageError.corruptRecord }
                return try Records.stored(db, sessionID: id)
            }
            let revisions = Set(sessions.flatMap(\.estimates).compactMap(\.inputs.profileRevision))
            let profiles = try revisions.compactMap { try Records.profile(db, revision: $0) }
            return (sessions, profiles)
        }
        let data: Data
        switch format {
        case .json:
            data = try PortableExport.json(PortableExport.document(sessions: snapshot.0, profiles: snapshot.1, selection: selection))
        case .csv:
            data = PortableExport.csv(sessions: snapshot.0, selection: selection)
        }
        return try writeExport(data, fileExtension: format.fileExtension)
    }

    #if os(iOS) && !targetEnvironment(simulator)
    private static let exportWriteOptions: Data.WritingOptions = [.atomic, .completeFileProtectionUnlessOpen]
    #else
    private static let exportWriteOptions: Data.WritingOptions = [.atomic]
    #endif

    func writeExport(_ data: Data, fileExtension: String) throws -> URL {
        try erased.withLock { isErased in
            guard !isErased else { throw StorageError.exportFailed }
            return try writeExportFile(data, fileExtension: fileExtension)
        }
    }

    private func writeExportFile(_ data: Data, fileExtension: String) throws -> URL {
        try security.prepareDirectory(exportDirectory)
        let file = exportDirectory.appendingPathComponent("somafuse-export-\(UUID().uuidString).\(fileExtension)")
        do {
            try data.write(to: file, options: Self.exportWriteOptions)
            try security.secure(file)
            try security.verify(file)
            try Task.checkCancellation()
            return file
        } catch {
            try? FileManager.default.removeItem(at: file)
            if error is CancellationError || error is StorageError { throw error }
            throw StorageError.exportFailed
        }
    }

    private func truncateLog() async {
        for attempt in 1...4 {
            if (try? await pool.writeWithoutTransaction { try $0.checkpoint(.truncate) }) != nil { return }
            try? await Task.sleep(for: .milliseconds(20 * attempt))
        }
    }
}
