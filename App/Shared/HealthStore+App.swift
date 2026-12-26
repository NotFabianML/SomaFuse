import Foundation
import SomaFuseCore
import SomaFuseScience
import SomaFuseStorage

extension HealthStore {
    func saveManual(_ entry: ManualWeightEntry, at instant: Date, in timeZone: TimeZone) async throws {
        let reading = try entry.confirmedReading(at: instant, in: timeZone)
        _ = try await saveConfirmed(reading.session, observations: [reading.observation])
        try? await recordLatestEstimates()
    }

    func saveScale(_ measurement: ScaleMeasurement, export: HealthConnection) async throws {
        let reading = try measurement.confirmedReading()
        _ = try await saveConfirmed(reading.session, observations: reading.observations)
        await export.exportConfirmed(session: reading.session, observations: reading.observations)
        try? await recordLatestEstimates()
    }

    func saveHeight(_ centimeters: Double?, at instant: Date) async throws {
        try await saveInputs(at: instant) { try ProfileInputs(heightCentimeters: centimeters, birthDate: $0.birthDate, sex: $0.sex) }
    }

    func saveBirthDate(_ birthDate: Date?, at instant: Date) async throws {
        try await saveInputs(at: instant) { try ProfileInputs(heightCentimeters: $0.heightCentimeters, birthDate: birthDate, sex: $0.sex) }
    }

    func saveSex(_ sex: BiologicalSex?, at instant: Date) async throws {
        try await saveInputs(at: instant) { try ProfileInputs(heightCentimeters: $0.heightCentimeters, birthDate: $0.birthDate, sex: sex) }
    }

    private func saveInputs(at instant: Date, change: (ProfileInputs) throws -> ProfileInputs) async throws {
        let current = try await activeProfile()?.inputs ?? ProfileInputs()
        try await saveProfile(Profile(revision: ProfileRevisionID(), createdAt: instant, inputs: try change(current)))
        try await recordLatestEstimates()
    }

    func profiles(usedBy sessions: [StoredSession]) async throws -> [ProfileRevisionID: Profile] {
        var profiles: [ProfileRevisionID: Profile] = [:]
        for revision in Set(sessions.flatMap(\.estimates).compactMap(\.inputs.profileRevision)) {
            profiles[revision] = try await profileRevision(revision)
        }
        return profiles
    }

    private func recordLatestEstimates(registry: EquationRegistry = .v1) async throws {
        guard let latest = try await recentSessions(limit: 1).first else { return }
        let snapshot = InputSnapshot(profile: try await activeProfile(), observations: latest.observations)
        let available = registry.entries.compactMap { entry -> Estimate? in
            guard let estimate = try? registry.evaluate(entry.model, sessionID: latest.session.id, snapshot: snapshot).estimate,
                  case .available = estimate.outcome
            else { return nil }
            return estimate
        }
        guard !available.isEmpty else { return }
        try await append(estimates: available)
    }
}

#if DEBUG
extension HealthStore {
    func seedDailyWeighIns(count: Int, endingDaysAgo: Int, now: Date = .now) async throws {
        for index in 0..<count {
            let days = endingDaysAgo + count - 1 - index
            guard let instant = Calendar.current.date(byAdding: .day, value: -days, to: now) else { continue }
            let entry = ManualWeightEntry(value: 80 - Double(index) * 0.05, unit: .kilogram)
            try await saveManual(entry, at: instant, in: .current)
        }
    }
}
#endif
