import Foundation
import Observation
import SomaFuseHealthContext
import SomaFuseWeightExport

@Observable
final class HealthConnection {
    enum Status: Equatable {
        case notConnected
        case connected
        case unavailable
        case notAuthorized
    }

    enum ExportProblem: Equatable {
        case unavailable
        case notAuthorized
    }

    static let flagLimit = 60

    private(set) var status: Status
    private(set) var exportProblem: ExportProblem?
    private(set) var workoutFlags: Set<UUID> = []
    var exportEnabled: Bool {
        didSet { defaults.set(exportEnabled, forKey: Key.export) }
    }

    let writer = HealthKitWeightWriter()
    let queue: WeightExportQueue
    private let reader = HealthKitContextReader()
    private let defaults: UserDefaults

    private enum Key {
        static let connected = "healthContextRequested"
        static let export = "healthWeightExportEnabled"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        status = defaults.bool(forKey: Key.connected) ? .connected : .notConnected
        exportEnabled = defaults.bool(forKey: Key.export)
        queue = WeightExportQueue(writer: writer, persistence: WeightExportFileStore.standard)
    }

    var isConnected: Bool { status == .connected }

    func connect() async {
        switch await reader.requestAuthorization() {
        case nil:
            defaults.set(true, forKey: Key.connected)
            status = .connected
        case .healthDataUnavailable?:
            status = .unavailable
        case .some:
            status = .notAuthorized
        }
    }

    func setExport(_ enabled: Bool) async {
        guard enabled else {
            exportEnabled = false
            exportProblem = nil
            return
        }
        do {
            try await writer.requestAuthorization()
            exportEnabled = true
            exportProblem = nil
            await queue.retryPending()
        } catch HealthKitWeightWriterError.unavailable {
            exportEnabled = false
            exportProblem = .unavailable
        } catch {
            exportEnabled = false
            exportProblem = .notAuthorized
        }
    }

    func reset() async throws {
        defaults.removeObject(forKey: Key.connected)
        defaults.removeObject(forKey: Key.export)
        status = .notConnected
        exportEnabled = false
        exportProblem = nil
        workoutFlags = []
        try await queue.clear()
    }

    func refreshFlags(for readings: [(id: UUID, capturedAt: Date)]) async {
        guard isConnected else {
            workoutFlags = []
            return
        }
        var flagged: Set<UUID> = []
        for reading in readings.prefix(Self.flagLimit) {
            let query = HealthContextQuery(weighIn: reading.capturedAt, deviceTimeZone: .current)
            if await reader.context(for: query).lastWorkoutEnd != nil { flagged.insert(reading.id) }
            if Task.isCancelled { return }
        }
        workoutFlags = flagged
    }
}
