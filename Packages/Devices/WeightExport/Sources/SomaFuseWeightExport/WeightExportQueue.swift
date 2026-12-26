import Foundation
import SomaFuseCore

public protocol WeightWriter: Sendable {
    func existingSampleID(syncIdentifier: String) async throws -> UUID?
    func save(_ write: WeightWrite) async throws -> UUID
    func delete(syncIdentifier: String) async throws
    func delete(sampleIDs: [UUID]) async throws
}

public enum WeightExportOutcome: Hashable, Sendable {
    case rejected(WeightExportRejection)
    case written
    case alreadyWritten
    case pending
}

public actor WeightExportQueue {
    private let writer: any WeightWriter
    private let persistence: (any WeightExportPersistence)?
    private var state = WeightExportState()
    private var loaded: Bool
    private var dirty = false
    private var deferredDeletions: [UUID] = []
    private var inFlight: Set<String> = []
    private var generation = 0

    public init(writer: any WeightWriter, persistence: (any WeightExportPersistence)? = nil) {
        self.writer = writer
        self.persistence = persistence
        if let persistence, let disk = Self.read(persistence) {
            state = disk
            loaded = true
        } else {
            loaded = persistence == nil
        }
    }

    public var pendingIdentifiers: Set<String> { Set(state.pending.keys) }
    public var completedIdentifiers: Set<String> { Set(state.written.keys) }
    public var pendingDeleteIdentifiers: Set<String> { state.pendingDeletes }

    public func samplesToDelete(for observationIDs: Set<UUID>) -> [UUID] {
        state.written.values.filter { observationIDs.contains($0.observationID) }.map(\.sampleID)
    }

    public func clear() throws {
        try persistence?.clear()
        generation += 1
        state = WeightExportState()
        deferredDeletions = []
        dirty = false
        loaded = true
    }

    public func submit(
        setting: WeightExportSetting,
        session: Session,
        observations: [Observation],
        canWrite: @Sendable () async -> Bool = { true }
    ) async -> WeightExportOutcome {
        switch WeightExportPolicy.plan(setting: setting, session: session, observations: observations) {
        case .failure(let rejection):
            return .rejected(rejection)
        case .success(let write):
            reloadIfNeeded()
            if state.written[write.syncIdentifier] != nil { return .alreadyWritten }
            state.pending[write.syncIdentifier] = write
            dirty = true
            flush()
            return await attempt(write.syncIdentifier, canWrite: canWrite)
        }
    }

    public func retryPending(setting: WeightExportSetting, canWrite: @Sendable () async -> Bool = { true }) async {
        let generation = self.generation
        reloadIfNeeded()
        flush()
        await processDeletes()
        guard setting == .on else { return }
        for identifier in state.pending.keys.sorted() {
            guard generation == self.generation else { return }
            _ = await attempt(identifier, canWrite: canWrite)
        }
    }

    public func sessionDeleted(_ sessionID: UUID) async {
        reloadIfNeeded()
        if loaded {
            applyDeletion(of: sessionID)
        } else {
            deferredDeletions.append(sessionID)
        }
        flush()
        await processDeletes()
    }

    private func applyDeletion(of sessionID: UUID) {
        for (identifier, write) in state.pending where write.sessionID == sessionID {
            state.pending[identifier] = nil
            state.pendingDeletes.insert(identifier)
        }
        for (identifier, sample) in state.written where sample.sessionID == sessionID {
            state.written[identifier] = nil
            state.pendingDeletes.insert(identifier)
        }
        dirty = true
    }

    private func processDeletes() async {
        guard loaded else { return }
        let generation = self.generation
        for identifier in state.pendingDeletes.sorted() {
            guard generation == self.generation else { return }
            do {
                try await writer.delete(syncIdentifier: identifier)
            } catch {
                continue
            }
            guard generation == self.generation else { return }
            state.pendingDeletes.remove(identifier)
            dirty = true
            flush()
        }
    }

    private func attempt(_ identifier: String, canWrite: @Sendable () async -> Bool) async -> WeightExportOutcome {
        guard loaded, let write = state.pending[identifier], !inFlight.contains(identifier) else { return .pending }
        let generation = self.generation
        inFlight.insert(identifier)
        defer { inFlight.remove(identifier) }
        let sampleID: UUID
        do {
            if let existing = try? await writer.existingSampleID(syncIdentifier: identifier) {
                sampleID = existing
            } else {
                guard await canWrite(), !Task.isCancelled, generation == self.generation,
                      state.pending[identifier] != nil else { return .pending }
                sampleID = try await writer.save(write)
            }
        } catch {
            return .pending
        }
        guard generation == self.generation else { return .pending }
        guard state.pending[identifier] != nil else {
            if (try? await writer.delete(syncIdentifier: identifier)) == nil, generation == self.generation {
                state.pendingDeletes.insert(identifier)
                dirty = true
                flush()
            }
            return .pending
        }
        state.pending[identifier] = nil
        state.written[identifier] = WrittenSample(sessionID: write.sessionID, observationID: write.observationID, sampleID: sampleID)
        dirty = true
        flush()
        return .written
    }

    private func reloadIfNeeded() {
        guard !loaded, let persistence, let disk = Self.read(persistence) else { return }
        var merged = disk
        merged.pending.merge(state.pending) { _, memory in memory }
        merged.written.merge(state.written) { _, memory in memory }
        merged.pendingDeletes.formUnion(state.pendingDeletes)
        state = merged
        loaded = true
        dirty = true
        for sessionID in deferredDeletions { applyDeletion(of: sessionID) }
        deferredDeletions = []
    }

    private func flush() {
        guard dirty, loaded, let persistence else { return }
        do {
            try persistence.save(JSONEncoder().encode(state))
            dirty = false
        } catch {
            dirty = true
        }
    }

    private static func read(_ persistence: any WeightExportPersistence) -> WeightExportState? {
        do {
            guard let data = try persistence.load() else { return WeightExportState() }
            return try JSONDecoder().decode(WeightExportState.self, from: data)
        } catch {
            return nil
        }
    }
}
