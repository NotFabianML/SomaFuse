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

    public init(store: HKHealthStore = HKHealthStore()) {
        self.store = store
    }

    public var isSharingAuthorized: Bool {
        HKHealthStore.isHealthDataAvailable() && store.authorizationStatus(for: bodyMass) == .sharingAuthorized
    }

    public func existingSampleID(syncIdentifier: String) async throws -> UUID? {
        guard HKHealthStore.isHealthDataAvailable() else { throw HealthKitWeightWriterError.unavailable }
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: bodyMass, predicate: ownPredicate(syncIdentifier: syncIdentifier))],
            sortDescriptors: [],
            limit: 1
        )
        return try await descriptor.result(for: store).first?.uuid
    }

    public func save(_ write: WeightWrite) async throws -> UUID {
        try await authorize(prompt: false)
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
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: bodyMass, predicate: ownPredicate(syncIdentifier: syncIdentifier))],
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
        try await authorize(prompt: true)
    }

    private func ownPredicate(syncIdentifier: String) -> NSPredicate {
        NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [syncIdentifier]),
            HKQuery.predicateForObjects(from: HKSource.default())
        ])
    }

    private func authorize(prompt: Bool) async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw HealthKitWeightWriterError.unavailable }
        if store.authorizationStatus(for: bodyMass) != .sharingAuthorized, prompt {
            try await store.requestAuthorization(toShare: [bodyMass], read: [])
        }
        guard store.authorizationStatus(for: bodyMass) == .sharingAuthorized else {
            throw HealthKitWeightWriterError.notAuthorized
        }
    }
}
#endif
