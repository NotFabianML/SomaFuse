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

    let synthetic: Bool
    let cases: [Series]
}

@Suite struct TrendsFixtureParityTests {
    @Test func swiftMatchesSharedPythonFixture() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Research/validation/fixtures/trends_cases.json"))
        let fixture = try JSONDecoder().decode(TrendsFixture.self, from: data)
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
    #endif
}
