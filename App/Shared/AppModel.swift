import Foundation
import Observation
import enum SomaFuseCore.BiologicalSex
import SomaFuseStorage

@Observable
final class AppModel {
    enum State {
        case loading
        case ready
        case unavailable
    }

    enum ProfileField: CaseIterable {
        case height
        case birthDate
        case sex
    }

    struct StoreUnavailable: Error {}

    private static let setupDismissedKey = "profileSetupDismissed"

    private(set) var state = State.loading
    private(set) var readings: [Reading] = []
    private(set) var heightCentimeters: Double?
    private(set) var birthDate: Date?
    private(set) var sex: BiologicalSex?
    private(set) var isProfileSetupDismissed = UserDefaults.standard.bool(forKey: AppModel.setupDismissedKey)
    private(set) var lab: [LabEntry] = []
    private(set) var bmiEstimates: [BMIEstimate] = []
    private(set) var compositionEstimates: [CompositionEstimate] = []
    let health = HealthConnection()
    let reminders = ReminderModel()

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
            #if DEBUG
            if ProcessInfo.processInfo.environment["SOMAFUSE_SEED_WEIGHINS"] == "1" {
                try await store.seedDailyWeighIns(count: 14, endingDaysAgo: 1)
            }
            #endif
            try await refresh(from: store)
            state = .ready
            await health.resumeExport()
        } catch {
            state = .unavailable
        }
    }

    var missingProfileFields: [ProfileField] {
        ProfileField.allCases.filter { field in
            switch field {
            case .height: heightCentimeters == nil
            case .birthDate: birthDate == nil
            case .sex: sex == nil
            }
        }
    }

    var showsProfileSetup: Bool {
        state == .ready && !isProfileSetupDismissed && !missingProfileFields.isEmpty
    }

    func dismissProfileSetup() {
        isProfileSetupDismissed = true
        UserDefaults.standard.set(true, forKey: Self.setupDismissedKey)
    }

    func save(_ entry: ManualWeightEntry) async throws {
        let store = try openStore()
        try await store.saveManual(entry, at: .now, in: .current)
        try? await refresh(from: store)
    }

    func save(_ measurement: ScaleMeasurement) async throws {
        let store = try openStore()
        try await store.saveScale(measurement, export: health)
        try? await refresh(from: store)
    }

    func saveHeight(_ centimeters: Double?) async throws {
        let store = try openStore()
        try await store.saveHeight(centimeters, at: .now)
        try await refresh(from: store)
    }

    func saveBirthDate(_ birthDate: Date?) async throws {
        let store = try openStore()
        try await store.saveBirthDate(birthDate, at: .now)
        try await refresh(from: store)
    }

    func saveSex(_ sex: BiologicalSex?) async throws {
        let store = try openStore()
        try await store.saveSex(sex, at: .now)
        try await refresh(from: store)
    }

    func delete(_ reading: Reading) async throws {
        let store = try openStore()
        _ = try await store.deleteSession(id: reading.id)
        await health.queue.sessionDeleted(reading.id)
        try await refresh(from: store)
    }

    func deleteAllReadings() async throws {
        let store = try openStore()
        for reading in readings {
            _ = try await store.deleteSession(id: reading.id)
            await health.queue.sessionDeleted(reading.id)
        }
        try await refresh(from: store)
    }

    func resumeHealth() async {
        guard state == .ready else { return }
        await health.refreshFlags(for: readings.map { ($0.id, $0.capturedAt) })
        await health.refreshEnergy()
        await health.refreshAccessNeeds()
        await health.resumeExport()
        await health.refreshFusionContext()
    }

    func export(_ format: ExportFormat) async throws -> URL {
        try await openStore().export(format, selection: ExportSelection())
    }

    func discardExports() {
        try? store?.purgeTemporaryExports()
    }

    func eraseAll() async throws {
        try await health.eraseExportQueue()
        do {
            if let store {
                try await store.eraseAll()
            } else if FileManager.default.fileExists(atPath: directory.path) {
                try FileManager.default.removeItem(at: directory)
            }
        } catch {
            await reopen()
            throw error
        }
        isProfileSetupDismissed = false
        UserDefaults.standard.removeObject(forKey: Self.setupDismissedKey)
        health.reset()
        await reminders.reset()
        await reopen()
    }

    private func reopen() async {
        store = nil
        readings = []
        heightCentimeters = nil
        birthDate = nil
        sex = nil
        lab = []
        bmiEstimates = []
        compositionEstimates = []
        state = .loading
        await load()
    }

    private func openStore() throws -> HealthStore {
        guard let store else { throw StoreUnavailable() }
        return store
    }

    private func refresh(from store: HealthStore) async throws {
        let sessions = try await store.recentSessions(limit: 1_000)
        let profile = try await store.activeProfile()
        readings = sessions.compactMap(Reading.init)
        bmiEstimates = sessions.flatMap(BMIEstimate.estimates)
        compositionEstimates = sessions.flatMap(CompositionEstimate.estimates)
        heightCentimeters = profile?.inputs.heightCentimeters
        birthDate = profile?.inputs.birthDate
        sex = profile?.inputs.sex
        lab = LabEntry.entries(sessions: sessions, profile: profile, profiles: try await store.profiles(usedBy: sessions))
    }
}
