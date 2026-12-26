#if canImport(HealthKit)
import Foundation
import HealthKit

public struct HealthKitContextReader: Sendable {
    private let lookback: TimeInterval = 48 * 3600
    private let workoutWindow: TimeInterval = 24 * 3600

    public init() {}

    private func excludingOwnApp(_ sources: Set<String>) -> Set<String> {
        sources.union(Bundle.main.bundleIdentifier.map { [$0] } ?? [])
    }

    private var readTypes: Set<HKObjectType>? {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        return [HKObjectType.workoutType(), sleepType]
    }

    private var requestTypes: Set<HKObjectType>? {
        guard var types = readTypes,
              let energy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
              let heartRate = HKObjectType.quantityType(forIdentifier: .restingHeartRate)
        else { return nil }
        types.formUnion([energy, heartRate])
        return types
    }

    public func requestAuthorization() async -> HealthUnavailableReason? {
        guard HKHealthStore.isHealthDataAvailable() else { return .healthDataUnavailable }
        guard let types = requestTypes else { return .healthDataUnavailable }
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
                excludedSources: excludingOwnApp(query.excludedSources)
            )
            return HealthContextBuilder.build(samples: samples, query: scoped)
        } catch {
            return .unavailable(.notAuthorized)
        }
    }

    public func workoutFlags(
        weighIns: [(id: UUID, at: Date)],
        deviceTimeZone: TimeZone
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
            allowedSources: nil,
            excludedSources: excludingOwnApp([])
        )
    }

    public func shortSleepFlags(
        weighIns: [(id: UUID, at: Date)],
        deviceTimeZone: TimeZone
    ) async -> Set<UUID> {
        guard let earliest = weighIns.map(\.at).min(), let latest = weighIns.map(\.at).max() else { return [] }
        guard HKHealthStore.isHealthDataAvailable(), let types = readTypes,
              let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [] }
        let store = HKHealthStore()
        guard let status = try? await store.statusForAuthorizationRequest(toShare: [], read: types),
              status == .unnecessary
        else { return [] }
        let range = HKQuery.predicateForSamples(withStart: earliest.addingTimeInterval(-lookback), end: latest, options: [])
        guard let fetched = try? await fetch(type: sleepType, predicate: range, store: store) else { return [] }
        let asleep = HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue)
        let sleeps = fetched.compactMap { sample -> HealthSample? in
            guard let category = sample as? HKCategorySample, asleep.contains(category.value) else { return nil }
            return map(sample, kind: .sleep)
        }
        return HealthContextBuilder.shortSleepFlags(
            weighIns: weighIns,
            sleeps: sleeps,
            deviceTimeZone: deviceTimeZone,
            excludedSources: excludingOwnApp([])
        )
    }

    public func activeEnergyDays(now: Date = .now) async -> [DailyValue] {
        await dailyValues(
            identifier: .activeEnergyBurned,
            options: .cumulativeSum,
            unit: .kilocalorie(),
            window: DailyEnergyEstimate.window(before: now, calendar: .current)
        ) { $0.sumQuantity() }
    }

    public func needsAdditionalAccess() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable(), let types = requestTypes else { return false }
        return (try? await HKHealthStore().statusForAuthorizationRequest(toShare: [], read: types)) == .shouldRequest
    }

    public func restingHeartRateDays(days: Int, now: Date = .now) async -> [DailyValue] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let start = calendar.date(byAdding: .day, value: -days, to: today) ?? today
        return await dailyValues(
            identifier: .restingHeartRate,
            options: .discreteAverage,
            unit: .count().unitDivided(by: .minute()),
            window: DateInterval(start: start, end: end)
        ) { $0.averageQuantity() }
    }

    private func dailyValues(
        identifier: HKQuantityTypeIdentifier,
        options: HKStatisticsOptions,
        unit: HKUnit,
        window: DateInterval,
        quantity: (HKStatistics) -> HKQuantity?
    ) async -> [DailyValue] {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKObjectType.quantityType(forIdentifier: identifier) else { return [] }
        let store = HKHealthStore()
        guard let status = try? await store.statusForAuthorizationRequest(toShare: [], read: [type]),
              status == .unnecessary
        else { return [] }
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(
                type: type,
                predicate: HKQuery.predicateForSamples(withStart: window.start, end: window.end)
            ),
            options: options,
            anchorDate: window.start,
            intervalComponents: DateComponents(day: 1)
        )
        guard let collection = try? await descriptor.result(for: store) else { return [] }
        return collection.statistics().compactMap { statistics in
            quantity(statistics).map { DailyValue(day: statistics.startDate, value: $0.doubleValue(for: unit)) }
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
