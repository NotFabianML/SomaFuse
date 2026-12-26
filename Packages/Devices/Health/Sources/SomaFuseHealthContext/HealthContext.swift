import Foundation

public enum HealthSampleKind: Sendable, Equatable {
    case workout
    case sleep
}

public struct HealthSample: Sendable, Equatable {
    public let id: UUID
    public let kind: HealthSampleKind
    public let start: Date
    public let end: Date
    public let sourceBundleIdentifier: String
    public let timeZone: TimeZone?

    public init(
        id: UUID,
        kind: HealthSampleKind,
        start: Date,
        end: Date,
        sourceBundleIdentifier: String,
        timeZone: TimeZone? = nil
    ) {
        self.id = id
        self.kind = kind
        self.start = start
        self.end = end
        self.sourceBundleIdentifier = sourceBundleIdentifier
        self.timeZone = timeZone
    }
}

public struct HealthSampleDelta: Sendable, Equatable {
    public let added: [HealthSample]
    public let deleted: Set<UUID>

    public init(added: [HealthSample] = [], deleted: Set<UUID> = []) {
        self.added = added
        self.deleted = deleted
    }
}

public enum HealthUnavailableReason: Sendable, Equatable {
    case notAuthorized
    case healthDataUnavailable
    case noData
}

public struct HealthContextQuery: Sendable, Equatable {
    public let weighIn: Date
    public let deviceTimeZone: TimeZone
    public let workoutWindow: TimeInterval
    public let allowedSources: Set<String>?
    public let excludedSources: Set<String>

    public init(
        weighIn: Date,
        deviceTimeZone: TimeZone,
        workoutWindow: TimeInterval = 24 * 3600,
        allowedSources: Set<String>? = nil,
        excludedSources: Set<String> = []
    ) {
        self.weighIn = weighIn
        self.deviceTimeZone = deviceTimeZone
        self.workoutWindow = workoutWindow
        self.allowedSources = allowedSources
        self.excludedSources = excludedSources
    }
}

public enum SleepContext: Sendable, Equatable {
    case available(duration: TimeInterval)
    case unavailable(HealthUnavailableReason)
}

public struct HealthContext: Sendable, Equatable {
    public let lastWorkoutEnd: Date?
    public let sleep: SleepContext

    public init(lastWorkoutEnd: Date?, sleep: SleepContext) {
        self.lastWorkoutEnd = lastWorkoutEnd
        self.sleep = sleep
    }

    public static func unavailable(_ reason: HealthUnavailableReason) -> HealthContext {
        HealthContext(lastWorkoutEnd: nil, sleep: .unavailable(reason))
    }
}

public enum HealthContextBuilder {
    public static let shortSleepThreshold: TimeInterval = 6 * 3600

    public static func build(
        samples: [HealthSample],
        delta: HealthSampleDelta = HealthSampleDelta(),
        query: HealthContextQuery
    ) -> HealthContext {
        var byID: [UUID: HealthSample] = [:]
        for sample in samples + delta.added { byID[sample.id] = sample }
        for id in delta.deleted { byID[id] = nil }

        let usable = byID.values.filter { isUsable($0, query: query) }

        let earliestWorkout = query.weighIn.addingTimeInterval(-query.workoutWindow)
        let lastWorkoutEnd = usable
            .filter { $0.kind == .workout && $0.end <= query.weighIn && $0.end >= earliestWorkout }
            .map(\.end)
            .max()

        return HealthContext(lastWorkoutEnd: lastWorkoutEnd, sleep: sleep(in: usable, query: query))
    }

    public static func workoutFlags(
        weighIns: [(id: UUID, at: Date)],
        workouts: [HealthSample],
        deviceTimeZone: TimeZone,
        workoutWindow: TimeInterval = 24 * 3600,
        allowedSources: Set<String>? = nil,
        excludedSources: Set<String> = []
    ) -> Set<UUID> {
        let filter = HealthContextQuery(
            weighIn: .distantPast,
            deviceTimeZone: deviceTimeZone,
            workoutWindow: workoutWindow,
            allowedSources: allowedSources,
            excludedSources: excludedSources
        )
        let ends = workouts
            .filter { $0.kind == .workout && isUsable($0, query: filter) }
            .map(\.end)
            .sorted()
        var flagged: Set<UUID> = []
        for weighIn in weighIns {
            let earliest = weighIn.at.addingTimeInterval(-workoutWindow)
            var low = 0
            var high = ends.count
            while low < high {
                let mid = (low + high) / 2
                if ends[mid] < earliest { low = mid + 1 } else { high = mid }
            }
            if low < ends.count, ends[low] <= weighIn.at { flagged.insert(weighIn.id) }
        }
        return flagged
    }

    public static func shortSleepFlags(
        weighIns: [(id: UUID, at: Date)],
        sleeps: [HealthSample],
        deviceTimeZone: TimeZone,
        threshold: TimeInterval = shortSleepThreshold,
        allowedSources: Set<String>? = nil,
        excludedSources: Set<String> = []
    ) -> Set<UUID> {
        let filter = HealthContextQuery(
            weighIn: .distantPast,
            deviceTimeZone: deviceTimeZone,
            allowedSources: allowedSources,
            excludedSources: excludedSources
        )
        let usable = sleeps.filter { $0.kind == .sleep && isUsable($0, query: filter) }
        var flagged: Set<UUID> = []
        for weighIn in weighIns {
            let query = HealthContextQuery(weighIn: weighIn.at, deviceTimeZone: deviceTimeZone)
            if case .available(let duration) = sleep(in: usable, query: query), duration < threshold {
                flagged.insert(weighIn.id)
            }
        }
        return flagged
    }

    public static func sleepNights(
        sleeps: [HealthSample],
        deviceTimeZone: TimeZone,
        excludedSources: Set<String> = []
    ) -> [DailyValue] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = deviceTimeZone
        let filter = HealthContextQuery(weighIn: .distantPast, deviceTimeZone: deviceTimeZone, excludedSources: excludedSources)
        let usable = sleeps.filter { $0.kind == .sleep && isUsable($0, query: filter) }
        let byNight = Dictionary(grouping: usable) {
            nightEndingDay(start: $0.start, timeZone: $0.timeZone, calendar: calendar)
        }
        return byNight.keys.sorted().compactMap { night in
            guard let next = calendar.date(byAdding: .day, value: 1, to: night) else { return nil }
            let intervals = (byNight[night] ?? [])
                .filter { $0.start < next }
                .map { (start: $0.start, end: min($0.end, next)) }
                .filter { $0.end > $0.start }
            guard let duration = mergedDuration(intervals) else { return nil }
            return DailyValue(day: night, value: duration)
        }
    }

    public static func latestValuePerNight(
        _ samples: [QuantitySample],
        deviceTimeZone: TimeZone
    ) -> [DailyValue] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = deviceTimeZone
        var latest: [Date: QuantitySample] = [:]
        for sample in samples {
            let night = nightEndingDay(start: sample.start, timeZone: sample.timeZone, calendar: calendar)
            if let previous = latest[night], previous.date >= sample.date { continue }
            latest[night] = sample
        }
        return latest.sorted { $0.key < $1.key }.map { DailyValue(day: $0.key, value: $0.value.value) }
    }

    private static func isUsable(_ sample: HealthSample, query: HealthContextQuery) -> Bool {
        sample.end >= sample.start
            && !query.excludedSources.contains(sample.sourceBundleIdentifier)
            && (query.allowedSources?.contains(sample.sourceBundleIdentifier) ?? true)
    }

    private static func sleep(in samples: [HealthSample], query: HealthContextQuery) -> SleepContext {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = query.deviceTimeZone
        let targetNight = calendar.startOfDay(for: query.weighIn)

        let intervals = samples
            .filter { $0.kind == .sleep && $0.start < query.weighIn && nightStart(of: $0, query: query) == targetNight }
            .map { (start: $0.start, end: min($0.end, query.weighIn)) }
            .filter { $0.end > $0.start }

        guard let duration = mergedDuration(intervals) else { return .unavailable(.noData) }
        return .available(duration: duration)
    }

    private static func mergedDuration(_ intervals: [(start: Date, end: Date)]) -> TimeInterval? {
        let sorted = intervals.sorted { $0.start < $1.start }
        guard var current = sorted.first else { return nil }
        var total: TimeInterval = 0
        for interval in sorted.dropFirst() {
            if interval.start <= current.end {
                current.end = max(current.end, interval.end)
            } else {
                total += current.end.timeIntervalSince(current.start)
                current = interval
            }
        }
        return total + current.end.timeIntervalSince(current.start)
    }

    private static func nightStart(of sample: HealthSample, query: HealthContextQuery) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = query.deviceTimeZone
        return nightEndingDay(start: sample.start, timeZone: sample.timeZone, calendar: calendar)
    }

    private static func nightEndingDay(start: Date, timeZone: TimeZone?, calendar: Calendar) -> Date {
        var sampleCalendar = calendar
        sampleCalendar.timeZone = timeZone ?? calendar.timeZone
        let day = sampleCalendar.startOfDay(for: start.addingTimeInterval(12 * 3600))
        let parts = sampleCalendar.dateComponents([.year, .month, .day], from: day)
        return calendar.date(from: parts) ?? day
    }
}
