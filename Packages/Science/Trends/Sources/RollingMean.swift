import Foundation

public struct TrendPoint: Hashable, Sendable {
    public let date: Date
    public let kilograms: Double

    public init(date: Date, kilograms: Double) {
        self.date = date
        self.kilograms = kilograms
    }
}

public struct RollingPoint: Hashable, Sendable {
    public let date: Date
    public let kilograms: Double
    public let sampleCount: Int
}

public struct RollingMean: Hashable, Sendable {
    public static let sevenDay = RollingMean(identifier: "rolling-mean-7d", version: 1, window: 7 * 86_400, minimumSamples: 3)

    public let identifier: String
    public let version: Int
    public let window: TimeInterval
    public let minimumSamples: Int

    public func summarize(_ points: [TrendPoint]) -> [RollingPoint] {
        let ordered = points.filter { $0.kilograms.isFinite }.sorted { $0.date < $1.date }
        return ordered.compactMap { point in
            let windowStart = point.date.addingTimeInterval(-window)
            let members = ordered.filter { $0.date > windowStart && $0.date <= point.date }
            guard members.count >= minimumSamples else { return nil }
            let mean = members.map(\.kilograms).reduce(0, +) / Double(members.count)
            return RollingPoint(date: point.date, kilograms: mean, sampleCount: members.count)
        }
    }
}
