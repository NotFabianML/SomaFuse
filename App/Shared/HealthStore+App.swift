import Foundation
import SomaFuseCore
import SomaFuseScience
import SomaFuseStorage
import SomaFuseXiaomi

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
        let inputs = try ProfileInputs(heightCentimeters: centimeters)
        try await saveProfile(Profile(revision: ProfileRevisionID(), createdAt: instant, inputs: inputs))
        try await recordLatestEstimates()
    }

    func profiles(usedBy session: StoredSession?) async throws -> [ProfileRevisionID: Profile] {
        var profiles: [ProfileRevisionID: Profile] = [:]
        for revision in Set(session?.estimates.compactMap(\.inputs.profileRevision) ?? []) {
            profiles[revision] = try await profileRevision(revision)
        }
        return profiles
    }

    private func recordLatestEstimates(registry: EquationRegistry = .v1) async throws {
        guard let latest = try await recentSessions(limit: 1).first else { return }
        let snapshot = InputSnapshot(profile: try await activeProfile(), observations: latest.observations, capabilities: latest.observations.scaleCapabilities)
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

private extension [Observation] {
    var scaleCapabilities: CapabilityDescriptor? {
        contains { $0.source.provider.rawValue == MiScaleCapabilities.provider } ? MiScaleCapabilities.descriptor : nil
    }
}
