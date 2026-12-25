import Foundation

public struct ModelEstimate: Hashable, Sendable {
    public let date: Date
    public let value: Double
    public let modelIdentifier: String
    public let modelVersion: String

    public init(date: Date, value: Double, modelIdentifier: String, modelVersion: String) {
        self.date = date
        self.value = value
        self.modelIdentifier = modelIdentifier
        self.modelVersion = modelVersion
    }
}

public struct EstimateSegment: Hashable, Sendable {
    public let modelIdentifier: String
    public let modelVersion: String
    public let estimates: [ModelEstimate]

    public var start: Date { estimates[0].date }
}

public struct TrendSegment: Hashable, Sendable {
    public let modelIdentifier: String
    public let modelVersion: String
    public let start: Date
    public let windows: [WindowSummary]
}

extension ModelEstimate {
    public static func segments(_ estimates: [ModelEstimate]) -> [EstimateSegment] {
        let ordered = estimates.sorted { $0.date < $1.date }
        var groups: [[ModelEstimate]] = []
        for estimate in ordered {
            if let last = groups.last?.last,
               last.modelIdentifier == estimate.modelIdentifier,
               last.modelVersion == estimate.modelVersion {
                groups[groups.count - 1].append(estimate)
            } else {
                groups.append([estimate])
            }
        }
        return groups.map {
            EstimateSegment(modelIdentifier: $0[0].modelIdentifier, modelVersion: $0[0].modelVersion, estimates: $0)
        }
    }

    public static func breakInstants(_ estimates: [ModelEstimate]) -> [Date] {
        segments(estimates).dropFirst().map(\.start)
    }
}
