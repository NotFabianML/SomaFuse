import Foundation
import SomaFuseCore
import SomaFuseStorage

extension HealthStore {
    func saveManual(_ entry: ManualWeightEntry, at instant: Date, in timeZone: TimeZone) async throws {
        let reading = try entry.confirmedReading(at: instant, in: timeZone)
        _ = try await saveConfirmed(reading.session, observations: [reading.observation])
    }

    func saveHeight(_ centimeters: Double?, at instant: Date) async throws {
        let inputs = try ProfileInputs(heightCentimeters: centimeters)
        try await saveProfile(Profile(revision: ProfileRevisionID(), createdAt: instant, inputs: inputs))
    }

    func activeHeight() async throws -> Double? {
        try await activeProfile()?.inputs.heightCentimeters
    }
}
