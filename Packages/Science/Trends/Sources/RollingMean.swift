import Foundation

public struct TrendPoint: Hashable, Sendable, Identifiable {
    public let id: UUID
    public let date: Date
    public let kilograms: Double

    public init(id: UUID = UUID(), date: Date, kilograms: Double) {
        self.id = id
        self.date = date
        self.kilograms = kilograms
    }
}

public struct RollingPoint: Hashable, Sendable {
    public let date: Date
    public let kilograms: Double
    public let sampleCount: Int
    public let standardError: Double
}

public struct RollingMean: Hashable, Sendable {
    public static let sevenDay = RollingMean(identifier: "rolling-mean-7d", version: 1, days: 7)
    public static let fourteenDay = RollingMean(identifier: "rolling-mean-14d", version: 1, days: 14)
    public static let thirtyDay = RollingMean(identifier: "rolling-mean-30d", version: 1, days: 30)
    public static let ninetyDay = RollingMean(identifier: "rolling-mean-90d", version: 1, days: 90)

    public let identifier: String
    public let version: Int
    public let window: TimeInterval
    public let minimumSamples: Int

    public init(identifier: String, version: Int, days: Int, minimumSamples: Int = 3) {
        self.identifier = identifier
        self.version = version
        self.window = TimeInterval(max(days, 1)) * 86_400
        self.minimumSamples = minimumSamples
    }

    public func summarize(_ points: [TrendPoint]) -> [RollingPoint] {
        windows(points.map { ($0.date, $0.kilograms) }).map {
            RollingPoint(date: $0.date, kilograms: $0.mean, sampleCount: $0.sampleCount, standardError: $0.standardError)
        }
    }

    public func summarize(_ estimates: [ModelEstimate]) -> [TrendSegment] {
        ModelEstimate.segments(estimates).map { segment in
            TrendSegment(
                modelIdentifier: segment.modelIdentifier,
                modelVersion: segment.modelVersion,
                start: segment.start,
                windows: windows(segment.estimates.map { ($0.date, $0.value) })
            )
        }
    }

    public static func standardError(of values: [Double], minimumSamples: Int) -> Double? {
        let count = values.count
        guard count >= max(minimumSamples, 2) else { return nil }
        let mean = values.reduce(0, +) / Double(count)
        let variance = values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(count - 1)
        return (variance / Double(count)).squareRoot()
    }

    private func windows(_ samples: [(date: Date, value: Double)]) -> [WindowSummary] {
        let ordered = samples.filter { $0.value.isFinite }.sorted { $0.date < $1.date }
        var lower = 0
        var upper = 0
        return ordered.compactMap { sample in
            let windowStart = sample.date.addingTimeInterval(-window)
            while ordered[lower].date <= windowStart { lower += 1 }
            while upper < ordered.count, ordered[upper].date <= sample.date { upper += 1 }
            let values = ordered[lower..<upper].map(\.value)
            guard let standardError = Self.standardError(of: values, minimumSamples: minimumSamples) else { return nil }
            return WindowSummary(
                date: sample.date,
                mean: values.reduce(0, +) / Double(values.count),
                sampleCount: values.count,
                standardError: standardError
            )
        }
    }
}

public struct WindowSummary: Hashable, Sendable {
    public let date: Date
    public let mean: Double
    public let sampleCount: Int
    public let standardError: Double
}
