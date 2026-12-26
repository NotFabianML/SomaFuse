import Foundation

public struct SleepSample: Hashable, Sendable {
    public let start: Date
    public let end: Date
    public let sourceIdentifier: String?
    public let timeZone: TimeZone?

    public init(start: Date, end: Date, sourceIdentifier: String? = nil, timeZone: TimeZone? = nil) {
        self.start = start
        self.end = end
        self.sourceIdentifier = sourceIdentifier
        self.timeZone = timeZone
    }
}

public struct ContextValueSample: Hashable, Sendable {
    public let start: Date
    public let end: Date
    public let value: Double
    public let sourceIdentifier: String?
    public let timeZone: TimeZone?

    public init(
        start: Date, end: Date, value: Double, sourceIdentifier: String? = nil, timeZone: TimeZone? = nil
    ) {
        self.start = start
        self.end = end
        self.value = value
        self.sourceIdentifier = sourceIdentifier
        self.timeZone = timeZone
    }
}

public struct WristTemperatureDeviation: Hashable, Sendable {
    public let sample: ContextValueSample
    public let baselineSamples: [ContextValueSample]
    public let deviationCelsius: Double

    public var baselineNightCount: Int { baselineSamples.count }
}

public enum WeighInContext {
    public static let version = "weigh-in-context-1"

    public static func sleep(
        samples: [SleepSample], weighIn: Date, calendar: Calendar, excludedSources: Set<String> = []
    ) -> TimeInterval? {
        guard weighIn.timeIntervalSinceReferenceDate.isFinite else { return nil }
        let targetNight = calendar.startOfDay(for: weighIn)
        let intervals = samples.filter {
            $0.start < weighIn && $0.end > $0.start && $0.end.timeIntervalSinceReferenceDate.isFinite
                && !($0.sourceIdentifier.map(excludedSources.contains) ?? false)
                && nightEndingDay(start: $0.start, timeZone: $0.timeZone, calendar: calendar) == targetNight
        }.sorted { $0.start < $1.start }

        guard let first = intervals.first else { return nil }
        var start = first.start
        var end = min(first.end, weighIn)
        var total: TimeInterval = 0
        for sample in intervals.dropFirst() {
            let clippedEnd = min(sample.end, weighIn)
            if sample.start <= end {
                end = max(end, clippedEnd)
            } else {
                total += end.timeIntervalSince(start)
                start = sample.start
                end = clippedEnd
            }
        }
        return total + end.timeIntervalSince(start)
    }

    public static func hrv(
        samples: [ContextValueSample], weighIn: Date, calendar: Calendar, excludedSources: Set<String> = []
    ) -> ContextValueSample? {
        guard weighIn.timeIntervalSinceReferenceDate.isFinite,
              let earliest = calendar.date(byAdding: .hour, value: -24, to: weighIn) else { return nil }
        return samples.filter {
            isUsable($0, weighIn: weighIn, excludedSources: excludedSources)
                && $0.end >= earliest && $0.value > 0
        }.max { $0.end < $1.end }
    }

    public static func wristTemperatureDeviation(
        samples: [ContextValueSample], weighIn: Date, calendar: Calendar, excludedSources: Set<String> = []
    ) -> WristTemperatureDeviation? {
        guard weighIn.timeIntervalSinceReferenceDate.isFinite else { return nil }
        let targetNight = calendar.startOfDay(for: weighIn)
        guard let earliest = calendar.date(byAdding: .day, value: -14, to: targetNight) else { return nil }

        var latestByNight: [Date: ContextValueSample] = [:]
        for sample in samples where isUsable(sample, weighIn: weighIn, excludedSources: excludedSources) {
            guard let night = nightEndingDay(start: sample.start, timeZone: sample.timeZone, calendar: calendar),
                  night >= earliest, night <= targetNight else { continue }
            if let previous = latestByNight[night], previous.end >= sample.end { continue }
            latestByNight[night] = sample
        }
        guard let sample = latestByNight.removeValue(forKey: targetNight),
              latestByNight.count >= 5 else { return nil }

        let baselineSamples = latestByNight.sorted { $0.key < $1.key }.map(\.value)
        let baseline = baselineSamples.reduce(0) { $0 + $1.value } / Double(baselineSamples.count)
        let deviation = sample.value - baseline
        guard deviation.isFinite else { return nil }
        return WristTemperatureDeviation(
            sample: sample, baselineSamples: baselineSamples, deviationCelsius: deviation
        )
    }

    private static func isUsable(
        _ sample: ContextValueSample, weighIn: Date, excludedSources: Set<String>
    ) -> Bool {
        sample.value.isFinite && sample.start.timeIntervalSinceReferenceDate.isFinite
            && sample.end >= sample.start && sample.end <= weighIn
            && !(sample.sourceIdentifier.map(excludedSources.contains) ?? false)
    }

    private static func nightEndingDay(start: Date, timeZone: TimeZone?, calendar: Calendar) -> Date? {
        guard start.timeIntervalSinceReferenceDate.isFinite else { return nil }
        var sampleCalendar = calendar
        sampleCalendar.timeZone = timeZone ?? calendar.timeZone
        let startDay = sampleCalendar.startOfDay(for: start)
        let dayOffset = sampleCalendar.component(.hour, from: start) >= 12 ? 1 : 0
        guard let night = sampleCalendar.date(byAdding: .day, value: dayOffset, to: startDay) else { return nil }
        let components = sampleCalendar.dateComponents([.era, .year, .month, .day], from: night)
        return calendar.date(from: components).map { calendar.startOfDay(for: $0) }
    }
}
