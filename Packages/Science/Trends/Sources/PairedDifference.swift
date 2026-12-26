import Foundation

public struct SessionValue: Hashable, Sendable {
    public let sessionID: UUID
    public let value: Double

    public init(sessionID: UUID, value: Double) {
        self.sessionID = sessionID
        self.value = value
    }
}

public struct ModelSeries: Hashable, Sendable {
    public let name: String
    public let values: [SessionValue]

    public init(name: String, values: [SessionValue]) {
        self.name = name
        self.values = values
    }
}

public struct PairedDifference: Hashable, Sendable {
    public let first: String
    public let second: String
    public let sessionCount: Int
    public let mean: Double
    public let standardDeviation: Double
}

public func pairedDifferences(series: [ModelSeries], minimumSessions: Int = 3) -> [PairedDifference] {
    series.indices.flatMap { i in
        series.indices.dropFirst(i + 1).compactMap { j -> PairedDifference? in
            let second = Dictionary(series[j].values.map { ($0.sessionID, $0.value) }, uniquingKeysWith: { $1 })
            let differences = series[i].values.compactMap { value in second[value.sessionID].map { value.value - $0 } }
            guard differences.count >= max(minimumSessions, 2) else { return nil }
            let mean = differences.reduce(0, +) / Double(differences.count)
            let variance = differences.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(differences.count - 1)
            return PairedDifference(
                first: series[i].name,
                second: series[j].name,
                sessionCount: differences.count,
                mean: mean,
                standardDeviation: variance.squareRoot()
            )
        }
    }
}
