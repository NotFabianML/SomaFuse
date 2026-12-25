#if canImport(HealthKit)
import Foundation
import HealthKit

public struct HealthKitContextReader: Sendable {
    private let lookback: TimeInterval = 48 * 3600

    public init() {}

    private var readTypes: Set<HKObjectType>? {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        return [HKObjectType.workoutType(), sleepType]
    }

    public func requestAuthorization() async -> HealthUnavailableReason? {
        guard HKHealthStore.isHealthDataAvailable() else { return .healthDataUnavailable }
        guard let types = readTypes else { return .healthDataUnavailable }
        do {
            try await HKHealthStore().requestAuthorization(toShare: [], read: types)
            return nil
        } catch {
            return .notAuthorized
        }
    }

    public func context(for query: HealthContextQuery) async -> HealthContext {
        guard HKHealthStore.isHealthDataAvailable() else { return .unavailable(.healthDataUnavailable) }
        let store = HKHealthStore()
        guard let types = readTypes, let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return .unavailable(.healthDataUnavailable)
        }
        guard let status = try? await store.statusForAuthorizationRequest(toShare: [], read: types),
              status == .unnecessary
        else {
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

    public func workoutFlags(
        weighIns: [(id: UUID, at: Date)],
        deviceTimeZone: TimeZone,
        workoutWindow: TimeInterval = 24 * 3600,
        allowedSources: Set<String>? = nil,
        excludedSources: Set<String> = []
    ) async -> Set<UUID> {
        guard let earliest = weighIns.map(\.at).min(), let latest = weighIns.map(\.at).max() else { return [] }
        guard HKHealthStore.isHealthDataAvailable(), let types = readTypes else { return [] }
        let store = HKHealthStore()
        guard let status = try? await store.statusForAuthorizationRequest(toShare: [], read: types),
              status == .unnecessary
        else { return [] }
        let range = HKQuery.predicateForSamples(
            withStart: earliest.addingTimeInterval(-workoutWindow),
            end: latest,
            options: []
        )
        guard let fetched = try? await fetch(type: HKObjectType.workoutType(), predicate: range, store: store) else {
            return []
        }
        return HealthContextBuilder.workoutFlags(
            weighIns: weighIns,
            workouts: fetched.map { map($0, kind: .workout) },
            deviceTimeZone: deviceTimeZone,
            workoutWindow: workoutWindow,
            allowedSources: allowedSources,
            excludedSources: excludedSources.union(Bundle.main.bundleIdentifier.map { [$0] } ?? [])
        )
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
