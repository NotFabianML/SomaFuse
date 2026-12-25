#if canImport(HealthKit)
import Foundation
import HealthKit

public struct HealthKitContextReader: Sendable {
    private let lookback: TimeInterval = 48 * 3600

    public init() {}

    public func context(for query: HealthContextQuery) async -> HealthContext {
        guard HKHealthStore.isHealthDataAvailable() else { return .unavailable(.healthDataUnavailable) }
        let store = HKHealthStore()
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return .unavailable(.healthDataUnavailable)
        }
        let types: Set<HKObjectType> = [HKObjectType.workoutType(), sleepType]
        do {
            try await store.requestAuthorization(toShare: [], read: types)
        } catch {
            return .unavailable(.notAuthorized)
        }

        let window = HKQuery.predicateForSamples(
            withStart: query.weighIn.addingTimeInterval(-lookback),
            end: query.weighIn,
            options: []
        )
        do {
            let workouts = try await fetch(type: HKObjectType.workoutType(), predicate: window, store: store)
            let sleeps = try await fetch(type: sleepType, predicate: window, store: store)
            let samples = workouts.compactMap { map($0, kind: .workout) }
                + sleeps.compactMap { sample in
                    guard let category = sample as? HKCategorySample,
                          HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue).contains(category.value)
                    else { return nil }
                    return map(sample, kind: .sleep)
                }
            guard !samples.isEmpty else { return .unavailable(.noData) }
            let scoped = HealthContextQuery(
                weighIn: query.weighIn,
                deviceTimeZone: query.deviceTimeZone,
                workoutWindow: query.workoutWindow,
                allowedSources: query.allowedSources,
                excludedSources: query.excludedSources.union(Bundle.main.bundleIdentifier.map { [$0] } ?? [])
            )
            return HealthContextBuilder.build(samples: samples, query: scoped)
        } catch {
            return .unavailable(.notAuthorized)
        }
    }

    private func fetch(type: HKSampleType, predicate: NSPredicate, store: HKHealthStore) async throws -> [HKSample] {
        try await withCheckedThrowingContinuation { continuation in
            let anchored = HKAnchoredObjectQuery(type: type, predicate: predicate, anchor: nil, limit: HKObjectQueryNoLimit) {
                _, added, _, _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: added ?? [])
                }
            }
            store.execute(anchored)
        }
    }

    private func map(_ sample: HKSample, kind: HealthSampleKind) -> HealthSample {
        let identifier = sample.metadata?[HKMetadataKeyTimeZone] as? String
        return HealthSample(
            id: sample.uuid,
            kind: kind,
            start: sample.startDate,
            end: sample.endDate,
            sourceBundleIdentifier: sample.sourceRevision.source.bundleIdentifier,
            timeZone: identifier.flatMap(TimeZone.init(identifier:))
        )
    }
}
#endif
