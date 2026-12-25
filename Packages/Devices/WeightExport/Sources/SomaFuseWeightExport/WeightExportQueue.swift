import Foundation
import SomaFuseCore

public protocol WeightWriter: Sendable {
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
    private var state: WeightExportState
    private var inFlight: Set<String> = []

    public init(writer: any WeightWriter, persistence: (any WeightExportPersistence)? = nil) {
        self.writer = writer
        self.persistence = persistence
        let data = try? persistence?.load()
        state = data.flatMap { try? JSONDecoder().decode(WeightExportState.self, from: $0) } ?? WeightExportState()
    }

    public var pendingIdentifiers: Set<String> { Set(state.pending.keys) }
    public var completedIdentifiers: Set<String> { Set(state.written.keys) }

    public func samplesToDelete(for observationIDs: Set<UUID>) -> [UUID] {
        state.written.values.filter { observationIDs.contains($0.observationID) }.map(\.sampleID)
    }

    public func clear() throws {
        state = WeightExportState()
        try persistence?.clear()
    }

    public func submit(
        setting: WeightExportSetting,
        session: Session,
        observations: [Observation]
    ) async -> WeightExportOutcome {
        switch WeightExportPolicy.plan(setting: setting, session: session, observations: observations) {
        case .failure(let rejection):
            return .rejected(rejection)
        case .success(let write):
            if state.written[write.syncIdentifier] != nil { return .alreadyWritten }
            state.pending[write.syncIdentifier] = write
            persist()
            return await attempt(write.syncIdentifier)
        }
    }

    public func retryPending() async {
        for identifier in state.pending.keys.sorted() {
            _ = await attempt(identifier)
        }
    }

    public func sessionDeleted(_ sessionID: UUID) async throws {
        state.pending = state.pending.filter { $0.value.sessionID != sessionID }
        persist()
        for (identifier, sample) in state.written where sample.sessionID == sessionID {
            try await writer.delete(syncIdentifier: identifier)
            state.written[identifier] = nil
            persist()
        }
    }

    private func attempt(_ identifier: String) async -> WeightExportOutcome {
        guard let write = state.pending[identifier], !inFlight.contains(identifier) else { return .pending }
        inFlight.insert(identifier)
        defer { inFlight.remove(identifier) }
        let sampleID: UUID
        do {
            sampleID = try await writer.save(write)
        } catch {
            return .pending
        }
        guard state.pending[identifier] != nil else {
            try? await writer.delete(syncIdentifier: identifier)
            return .pending
        }
        state.pending[identifier] = nil
        state.written[identifier] = WrittenSample(sessionID: write.sessionID, observationID: write.observationID, sampleID: sampleID)
        persist()
        return .written
    }

    private func persist() {
        guard let persistence, let data = try? JSONEncoder().encode(state) else { return }
        try? persistence.save(data)
    }
}
