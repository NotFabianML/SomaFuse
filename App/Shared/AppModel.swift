import Foundation
import Observation
import SomaFuseStorage

@Observable
final class AppModel {
    enum State {
        case loading
        case ready
        case unavailable
    }

    struct StoreUnavailable: Error {}

    private(set) var state = State.loading
    private(set) var readings: [Reading] = []
    private(set) var heightCentimeters: Double?

    private let directory: URL
    private var store: HealthStore?

    init(directory: URL) {
        self.directory = directory
    }

    func load() async {
        guard store == nil else { return }
        do {
            let store = try await HealthStore.open(directory: directory)
            self.store = store
            try? store.purgeTemporaryExports()
            try await refresh(from: store)
            state = .ready
        } catch {
            state = .unavailable
        }
    }

    func save(_ entry: ManualWeightEntry) async throws {
        let store = try openStore()
        try await store.saveManual(entry, at: .now, in: .current)
        try await refresh(from: store)
    }

    func saveHeight(_ centimeters: Double?) async throws {
        try await openStore().saveHeight(centimeters, at: .now)
        heightCentimeters = centimeters
    }

    func delete(_ reading: Reading) async throws {
        let store = try openStore()
        _ = try await store.deleteSession(id: reading.id)
        try await refresh(from: store)
    }

    func export(_ format: ExportFormat) async throws -> URL {
        try await openStore().export(format, selection: ExportSelection())
    }

    func discardExports() {
        try? store?.purgeTemporaryExports()
    }

    func eraseAll() async throws {
        try await openStore().eraseAll()
        store = nil
        readings = []
        heightCentimeters = nil
        state = .loading
        await load()
    }

    private func openStore() throws -> HealthStore {
        guard let store else { throw StoreUnavailable() }
        return store
    }

    private func refresh(from store: HealthStore) async throws {
        readings = try await store.recentSessions(limit: 50).compactMap(Reading.init)
        heightCentimeters = try await store.activeHeight()
    }
}
