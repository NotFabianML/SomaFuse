import Foundation
import SomaFuseCore

public protocol WeightWriter: Sendable {
    func save(_ write: WeightWrite) async throws
    func delete(syncIdentifier: String) async throws
}

public enum WeightExportOutcome: Hashable, Sendable {
    case rejected(WeightExportRejection)
    case written
    case alreadyWritten
    case pending
}

public actor WeightExportQueue {
    private let writer: any WeightWriter
    private var pending: [String: WeightWrite] = [:]
    private var completed: [String: WeightWrite] = [:]
    private var inFlight: Set<String> = []

    public init(writer: any WeightWriter) {
        self.writer = writer
    }

    public var pendingIdentifiers: Set<String> { Set(pending.keys) }
    public var completedIdentifiers: Set<String> { Set(completed.keys) }

    public func submit(
        setting: WeightExportSetting,
        session: Session,
        observations: [Observation]
    ) async -> WeightExportOutcome {
        switch WeightExportPolicy.plan(setting: setting, session: session, observations: observations) {
        case .failure(let rejection):
            return .rejected(rejection)
        case .success(let write):
            if completed[write.syncIdentifier] != nil { return .alreadyWritten }
            pending[write.syncIdentifier] = write
            return await attempt(write.syncIdentifier)
        }
    }

    public func retryPending() async {
        for identifier in pending.keys.sorted() {
            _ = await attempt(identifier)
        }
    }

    public func sessionDeleted(_ sessionID: UUID) async throws {
        pending = pending.filter { $0.value.sessionID != sessionID }
        for (identifier, write) in completed where write.sessionID == sessionID {
            try await writer.delete(syncIdentifier: identifier)
            completed[identifier] = nil
        }
    }

    private func attempt(_ identifier: String) async -> WeightExportOutcome {
        guard let write = pending[identifier], !inFlight.contains(identifier) else { return .pending }
        inFlight.insert(identifier)
        defer { inFlight.remove(identifier) }
        do {
            try await writer.save(write)
        } catch {
            return .pending
        }
        guard pending[identifier] != nil else {
            try? await writer.delete(syncIdentifier: identifier)
            return .pending
        }
        pending[identifier] = nil
        completed[identifier] = write
        return .written
    }
}
