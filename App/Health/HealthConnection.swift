import Foundation
import HealthKit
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
        case writeFailed
    }

    private(set) var status: Status
    var exportProblem: ExportProblem?
    private(set) var workoutFlags: Set<UUID> = []
    private(set) var shortSleepFlags: Set<UUID> = []
    private(set) var activeEnergyDays: [DailyValue] = []
    private(set) var restingHeartRateDays: [DailyValue] = []
    private(set) var isConnecting = false
    private(set) var needsAdditionalAccess = false
    var exportEnabled: Bool {
        didSet { defaults.set(exportEnabled, forKey: Key.export) }
    }

    let writer = HealthKitWeightWriter()
    let queue: WeightExportQueue
    private let reader = HealthKitContextReader()
    private let defaults: UserDefaults
    private var exportGeneration = 0
    private var flagsGeneration = 0
    private var energyGeneration = 0
    private var restingHeartRateGeneration = 0

    private static var readTypes: Set<HKObjectType> {
        let identifiers: [HKQuantityTypeIdentifier] = [.activeEnergyBurned, .restingHeartRate]
        var types: Set<HKObjectType> = [HKObjectType.workoutType()]
        types.formUnion(identifiers.compactMap { HKObjectType.quantityType(forIdentifier: $0) })
        types.formUnion(HKObjectType.categoryType(forIdentifier: .sleepAnalysis).map { [$0] } ?? [])
        return types
    }

    private enum Key {
        static let connected = "healthContextRequested"
        static let export = "healthWeightExportEnabled"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        status = defaults.bool(forKey: Key.connected) ? .connected : .notConnected
        #if DEBUG
        if FakeHealthFlags.isRequested { status = .connected }
        #endif
        exportEnabled = defaults.bool(forKey: Key.export)
        queue = WeightExportQueue(writer: writer, persistence: WeightExportFileStore.standard)
    }

    var isConnected: Bool { status == .connected }

    var exportConsent: @MainActor @Sendable () -> Bool {
        let generation = exportGeneration
        return { self.exportEnabled && self.exportGeneration == generation }
    }

    func connect() async {
        isConnecting = true
        defer { isConnecting = false }
        switch await reader.requestAuthorization() {
        case nil:
            defaults.set(true, forKey: Key.connected)
            status = .connected
            needsAdditionalAccess = false
            await refreshEnergy()
            await refreshRestingHeartRate()
        case .healthDataUnavailable?:
            status = .unavailable
        case .some:
            status = .notAuthorized
        }
    }

    func setExport(_ enabled: Bool) async {
        exportGeneration += 1
        let generation = exportGeneration
        guard enabled else {
            exportEnabled = false
            exportProblem = nil
            return
        }
        exportProblem = nil
        do {
            try await writer.requestAuthorization()
            guard generation == exportGeneration else { return }
            exportEnabled = true
            exportProblem = nil
            await queue.retryPending(setting: .on, canWrite: exportConsent)
        } catch HealthKitWeightWriterError.unavailable {
            guard generation == exportGeneration else { return }
            exportEnabled = false
            exportProblem = .unavailable
        } catch {
            guard generation == exportGeneration else { return }
            exportEnabled = false
            exportProblem = .notAuthorized
        }
    }

    func resumeExport() async {
        let generation = exportGeneration
        if exportEnabled {
            if !HKHealthStore.isHealthDataAvailable() {
                exportEnabled = false
                exportProblem = .unavailable
            } else if !(await writer.isSharingAuthorized) {
                exportEnabled = false
                exportProblem = .notAuthorized
            }
        }
        guard generation == exportGeneration else { return }
        await queue.retryPending(setting: exportEnabled ? .on : .off, canWrite: exportConsent)
        if exportProblem == .writeFailed, await queue.pendingIdentifiers.isEmpty { exportProblem = nil }
    }

    func refreshAccessNeeds() async {
        guard isConnected, HKHealthStore.isHealthDataAvailable() else {
            needsAdditionalAccess = false
            return
        }
        #if DEBUG
        if FakeHealthFlags.isRequested { return }
        #endif
        let status = try? await HKHealthStore().statusForAuthorizationRequest(toShare: [], read: Self.readTypes)
        needsAdditionalAccess = isConnected && status == .shouldRequest
    }

    func eraseExportQueue() async throws {
        exportGeneration += 1
        try await queue.clear()
    }

    func reset() {
        exportGeneration += 1
        flagsGeneration += 1
        energyGeneration += 1
        restingHeartRateGeneration += 1
        activeEnergyDays = []
        restingHeartRateDays = []
        defaults.removeObject(forKey: Key.connected)
        status = .notConnected
        exportEnabled = false
        defaults.removeObject(forKey: Key.export)
        exportProblem = nil
        needsAdditionalAccess = false
        workoutFlags = []
        shortSleepFlags = []
    }

    func refreshEnergy() async {
        let generation = energyGeneration
        guard isConnected else {
            activeEnergyDays = []
            return
        }
        #if DEBUG
        if FakeHealthFlags.isRequested {
            activeEnergyDays = FakeHealthFlags.activeEnergyDays(now: .now)
            return
        }
        #endif
        let days = await reader.activeEnergyDays()
        if Task.isCancelled || generation != energyGeneration || !isConnected { return }
        activeEnergyDays = days
    }

    func refreshRestingHeartRate() async {
        let generation = restingHeartRateGeneration
        guard isConnected else {
            restingHeartRateDays = []
            return
        }
        #if DEBUG
        if FakeHealthFlags.isRequested {
            restingHeartRateDays = FakeHealthFlags.restingHeartRateDays(now: .now)
            return
        }
        #endif
        let days = await reader.restingHeartRateDays(days: 400)
        if Task.isCancelled || generation != restingHeartRateGeneration || !isConnected { return }
        restingHeartRateDays = days
    }

    func refreshFlags(for readings: [(id: UUID, capturedAt: Date)]) async {
        let generation = flagsGeneration
        guard isConnected else {
            workoutFlags = []
            shortSleepFlags = []
            return
        }
        #if DEBUG
        if FakeHealthFlags.isRequested {
            (workoutFlags, shortSleepFlags) = FakeHealthFlags.flags(for: readings)
            return
        }
        #endif
        let weighIns = readings.map { (id: $0.id, at: $0.capturedAt) }
        async let workouts = reader.workoutFlags(weighIns: weighIns, deviceTimeZone: .current)
        async let shortSleep = reader.shortSleepFlags(weighIns: weighIns, deviceTimeZone: .current)
        let (workoutResult, sleepResult) = await (workouts, shortSleep)
        if Task.isCancelled || generation != flagsGeneration || !isConnected { return }
        workoutFlags = workoutResult
        shortSleepFlags = sleepResult
    }
}
