import Foundation
import Testing
@testable import SomaFuseTrends

private let windows: [(days: Int, mean: RollingMean)] = [
    (7, .sevenDay), (14, .fourteenDay), (30, .thirtyDay), (90, .ninetyDay)
]
private let secondsPerDay: Double = 86_400

private struct TrendsFixture: Decodable {
    struct Series: Decodable {
        struct Sample: Decodable {
            let day: Int
            let value: Double
            let modelIdentifier: String
            let modelVersion: String

            var estimate: ModelEstimate {
                ModelEstimate(
                    date: Date(timeIntervalSince1970: Double(day) * secondsPerDay),
                    value: value,
                    modelIdentifier: modelIdentifier,
                    modelVersion: modelVersion
                )
            }
        }

        struct Segment: Decodable {
            struct Point: Decodable {
                let day: Int
                let mean: Double
                let sampleCount: Int
                let standardError: Double
            }

            let startDay: Int
            let modelIdentifier: String
            let modelVersion: String
            let points: [Point]
        }

        let id: String
        let samples: [Sample]
        let windows: [String: [Segment]]
    }

    struct Comparison: Decodable {
        struct Named: Decodable {
            struct Value: Decodable {
                let session: Int
                let value: Double
            }

            let name: String
            let values: [Value]
        }

        struct Expected: Decodable {
            let first: String
            let second: String
            let sessionCount: Int
            let mean: Double
            let standardDeviation: Double
        }

        let id: String
        let series: [Named]
        let expected: [Expected]
    }

    let synthetic: Bool
    let cases: [Series]
    let comparisons: [Comparison]
}

private func sessionID(_ number: Int) -> UUID {
    UUID(uuidString: "00000000-0000-0000-0000-" + String(format: "%012d", number))!
}

private func loadFixture() throws -> TrendsFixture {
    let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    let data = try Data(contentsOf: root.appendingPathComponent("Research/validation/fixtures/trends_cases.json"))
    return try JSONDecoder().decode(TrendsFixture.self, from: data)
}

@Suite struct TrendsFixtureParityTests {
    @Test func swiftMatchesSharedPythonFixture() throws {
        let fixture = try loadFixture()
        try #require(fixture.synthetic)
        try #require(!fixture.cases.isEmpty)

        for series in fixture.cases {
            let estimates = series.samples.map(\.estimate)
            for (days, mean) in windows {
                let context = "\(series.id), \(days) days"
                let expected = try #require(series.windows[String(days)], "\(context)")
                let actual = mean.summarize(estimates)
                #expect(actual.count == expected.count, "\(context)")
                #expect(
                    ModelEstimate.breakInstants(estimates).map(\.timeIntervalSince1970)
                        == expected.dropFirst().map { Double($0.startDay) * secondsPerDay },
                    "\(context)"
                )

                for (segment, reference) in zip(actual, expected) {
                    #expect(segment.start.timeIntervalSince1970 == Double(reference.startDay) * secondsPerDay, "\(context)")
                    #expect(segment.modelIdentifier == reference.modelIdentifier, "\(context)")
                    #expect(segment.modelVersion == reference.modelVersion, "\(context)")
                    #expect(segment.windows.count == reference.points.count, "\(context)")
                    for (point, target) in zip(segment.windows, reference.points) {
                        #expect(point.date.timeIntervalSince1970 == Double(target.day) * secondsPerDay, "\(context)")
                        #expect(point.sampleCount == target.sampleCount, "\(context)")
                        #expect(abs(point.mean - target.mean) <= 1e-9, "\(context)")
                        #expect(abs(point.standardError - target.standardError) <= 1e-9, "\(context)")
                    }
                }
            }
        }
    }

    @Test func pairedDifferencesKeepLastValuePerSession() throws {
        let first = ModelSeries(name: "A", values: [
            SessionValue(sessionID: sessionID(1), value: 99),
            SessionValue(sessionID: sessionID(1), value: 5),
            SessionValue(sessionID: sessionID(2), value: 8)
        ])
        let second = ModelSeries(name: "B", values: [
            SessionValue(sessionID: sessionID(1), value: 99),
            SessionValue(sessionID: sessionID(1), value: 4),
            SessionValue(sessionID: sessionID(2), value: 5)
        ])

        #expect(pairedDifferences(series: [first, second]).isEmpty)
        let pair = try #require(pairedDifferences(series: [first, second], minimumSessions: 2).first)
        #expect(pair.sessionCount == 2)
        #expect(pair.mean == 2)
        #expect(pair.standardDeviation == Double(2).squareRoot())
    }

    @Test func pairedDifferencesMatchSharedPythonFixture() throws {
        let fixture = try loadFixture()
        for comparison in fixture.comparisons {
            let series = comparison.series.map { named in
                ModelSeries(
                    name: named.name,
                    values: named.values.map { SessionValue(sessionID: sessionID($0.session), value: $0.value) }
                )
            }
            let actual = pairedDifferences(series: series)
            #expect(actual.count == comparison.expected.count, "\(comparison.id)")
            for (pair, target) in zip(actual, comparison.expected) {
                #expect([pair.first, pair.second] == [target.first, target.second], "\(comparison.id)")
                #expect(pair.sessionCount == target.sessionCount, "\(comparison.id)")
                #expect(abs(pair.mean - target.mean) <= 1e-9, "\(comparison.id)")
                #expect(abs(pair.standardDeviation - target.standardDeviation) <= 1e-9, "\(comparison.id)")
            }
        }
    }

    #if !DEBUG
    @Test func fiveYearsOfDailyReadingsCompleteWithinBudget() {
        let readings = (0..<1826).map { day in
            TrendPoint(
                date: Date(timeIntervalSince1970: Double(day) * secondsPerDay),
                kilograms: 70 + Double(day % 11) / 10
            )
        }
        let clock = ContinuousClock()
        let start = clock.now
        let summaries = windows.map { $0.mean.summarize(readings) }
        let elapsed = start.duration(to: clock.now)

        #expect(elapsed < .milliseconds(500), "All four windows took \(elapsed)")
        for ((days, _), summary) in zip(windows, summaries) {
            #expect(summary.count == readings.count - 2)
            #expect(summary.last?.sampleCount == days)
        }
    }

    @Test func twoYearsOfDailyReadingsAcrossFourModelsCompleteWithinBudget() {
        let models = (0..<4).map { model in
            (0..<730).map { day in
                ModelEstimate(
                    date: Date(timeIntervalSince1970: Double(day) * secondsPerDay),
                    value: 20 + Double(model) + Double(day % 11) / 10,
                    modelIdentifier: "model-\(model)",
                    modelVersion: "1"
                )
            }
        }
        let clock = ContinuousClock()
        let start = clock.now
        let summaries = models.flatMap { estimates in windows.map { $0.mean.summarize(estimates) } }
        let elapsed = start.duration(to: clock.now)

        #expect(elapsed < .milliseconds(500), "Four models took \(elapsed)")
        for summary in summaries {
            #expect(summary.first?.windows.count == 728)
        }
    }
    #endif
}
