#if canImport(HealthKit)
import Foundation
import HealthKit

public enum HealthKitWeightWriterError: Error, Hashable, Sendable {
    case unavailable
    case notAuthorized
}

public actor HealthKitWeightWriter: WeightWriter {
    private let store: HKHealthStore
    private let bodyMass = HKQuantityType(.bodyMass)
    private var authorized = false

    public init(store: HKHealthStore = HKHealthStore()) {
        self.store = store
    }

    public func save(_ write: WeightWrite) async throws -> UUID {
        try await authorizeIfNeeded()
        let quantity = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: write.kilograms)
        let sample = HKQuantitySample(
            type: bodyMass,
            quantity: quantity,
            start: write.capturedAt,
            end: write.capturedAt,
            metadata: [
                HKMetadataKeySyncIdentifier: write.syncIdentifier,
                HKMetadataKeySyncVersion: NSNumber(value: write.syncVersion)
            ]
        )
        try await store.save(sample)
        return sample.uuid
    }

    public func delete(syncIdentifier: String) async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw HealthKitWeightWriterError.unavailable }
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [syncIdentifier]),
            HKQuery.predicateForObjects(from: HKSource.default())
        ])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: bodyMass, predicate: predicate)],
            sortDescriptors: []
        )
        let samples = try await descriptor.result(for: store)
        guard !samples.isEmpty else { return }
        try await store.delete(samples)
    }

    public func delete(sampleIDs: [UUID]) async throws {
        guard !sampleIDs.isEmpty else { return }
        guard HKHealthStore.isHealthDataAvailable() else { throw HealthKitWeightWriterError.unavailable }
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObjects(with: Set(sampleIDs)),
            HKQuery.predicateForObjects(from: HKSource.default())
        ])
        try await store.deleteObjects(of: bodyMass, predicate: predicate)
    }

    public func requestAuthorization() async throws {
        try await authorizeIfNeeded()
    }

    private func authorizeIfNeeded() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw HealthKitWeightWriterError.unavailable }
        guard !authorized else { return }
        try await store.requestAuthorization(toShare: [bodyMass], read: [])
        guard store.authorizationStatus(for: bodyMass) == .sharingAuthorized else {
            throw HealthKitWeightWriterError.notAuthorized
        }
        authorized = true
    }
}
#endif
