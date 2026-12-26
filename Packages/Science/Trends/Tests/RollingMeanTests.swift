import Foundation
import SomaFuseCore
import SomaFuseTrends
import Testing

private let day: TimeInterval = 86_400
private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

private func point(_ dayOffset: Double, _ kilograms: Double) -> TrendPoint {
    TrendPoint(date: start.addingTimeInterval(dayOffset * day), kilograms: kilograms)
}

@Test func sparseHistoryProducesNoSummary() {
    #expect(RollingMean.sevenDay.summarize([point(0, 70), point(1, 71)]).isEmpty)
}

@Test func summaryUsesOnlyReadingsInsideTheTrailingWindow() {
    let points = [point(0, 70), point(1, 71), point(2, 72), point(10, 80), point(11, 81), point(12, 82)]
    let summary = RollingMean.sevenDay.summarize(points.shuffled())
    #expect(summary.map(\.kilograms) == [71, 81])
    #expect(summary.map(\.sampleCount) == [3, 3])
    #expect(summary.map(\.date) == [point(2, 0).date, point(12, 0).date])
}

@Test func missingDaysAreNotFilled() {
    let summary = RollingMean.sevenDay.summarize([point(0, 70), point(3, 70), point(6, 73), point(9, 76)])
    #expect(summary.count == 2)
    #expect(summary.last?.kilograms == 73)
}

private func weight(_ dayOffset: Double, _ value: Double, _ unit: MeasurementUnit) throws -> Observation {
    try Observation(
        id: UUID(),
        sessionID: UUID(),
        metric: .weight,
        origin: .measured,
        input: .scalar(Scalar(value)),
        inputUnit: unit,
        source: Source(
            provider: Identifier("synthetic"),
            key: Identifier("scale-1"),
            acquiredAt: start.addingTimeInterval(dayOffset * day),
            sampleID: nil
        )
    )
}

private func trendPoint(_ observation: Observation) throws -> TrendPoint {
    guard case .scalar(let scalar) = observation.value else { throw CoreError.missingInputs }
    return TrendPoint(date: observation.source.acquiredAt, kilograms: scalar.value)
}

@Test func unitSwitchInsideWindowAveragesExactKilograms() throws {
    let readings = try [
        weight(0, 70, .kilogram),
        weight(1, 154.32358, .pound),
        weight(2, 140, .jin)
    ]
    let summary = RollingMean.sevenDay.summarize(try readings.map(trendPoint))
    let expectedPound = 154.32358 * 0.45359237
    #expect(summary.count == 1)
    #expect(summary[0].sampleCount == 3)
    #expect(abs(summary[0].kilograms - (70 + expectedPound + 70) / 3) < 1e-12)
}

@Test func unitSwitchKeepsRawInputAndExactFactors() throws {
    let pound = try weight(0, 200, .pound)
    let jin = try weight(0, 130, .jin)
    #expect(pound.input == .scalar(try Scalar(200)))
    #expect(pound.inputUnit == .pound)
    #expect(pound.value == .scalar(try Scalar(200 * 0.45359237)))
    #expect(jin.input == .scalar(try Scalar(130)))
    #expect(jin.inputUnit == .jin)
    #expect(jin.value == .scalar(try Scalar(65)))
}

@Test func windowWithMissingDayUsesCalendarTimeNotSampleCount() throws {
    let readings = try [
        weight(0, 70, .kilogram),
        weight(1, 70, .kilogram),
        weight(3, 140, .jin),
        weight(7, 76, .kilogram)
    ]
    let summary = RollingMean.sevenDay.summarize(try readings.map(trendPoint))
    #expect(summary.map(\.sampleCount) == [3, 3])
    #expect(summary.map(\.kilograms) == [70, 72])
    #expect(summary.map(\.date) == [start.addingTimeInterval(3 * day), start.addingTimeInterval(7 * day)])
}

@Test func windowVariantsKeepIdentityAndReachLongerHistory() {
    let points = (0..<10).map { point(Double($0) * 5, 70) }
    #expect(RollingMean.sevenDay.identifier == "rolling-mean-7d" && RollingMean.sevenDay.version == 1)
    #expect(RollingMean.sevenDay.summarize(points).isEmpty)
    #expect(RollingMean.fourteenDay.summarize(points).count == 8)
    #expect(RollingMean.ninetyDay.identifier == "rolling-mean-90d")
}

private func estimate(_ dayOffset: Double, _ value: Double, version: String) -> ModelEstimate {
    ModelEstimate(
        date: start.addingTimeInterval(dayOffset * day),
        value: value,
        modelIdentifier: "synthetic-model",
        modelVersion: version
    )
}

@Test func versionChangeSplitsSegmentsAndExposesBreakInstant() {
    let estimates = [
        estimate(0, 20, version: "1"), estimate(1, 20, version: "1"), estimate(2, 20, version: "1"),
        estimate(3, 30, version: "2"), estimate(4, 30, version: "2"), estimate(5, 30, version: "2")
    ]
    #expect(ModelEstimate.segments(estimates.shuffled()).map(\.modelVersion) == ["1", "2"])
    #expect(ModelEstimate.breakInstants(estimates) == [start.addingTimeInterval(3 * day)])
}

@Test func windowNeverAveragesAcrossModelBreak() {
    let estimates = [
        estimate(0, 20, version: "1"), estimate(1, 20, version: "1"),
        estimate(2, 30, version: "2"), estimate(3, 30, version: "2"), estimate(4, 30, version: "2")
    ]
    let segments = RollingMean.sevenDay.summarize(estimates)
    #expect(segments.map(\.windows.count) == [0, 1])
    #expect(segments[1].windows[0].mean == 30)
}

@Test func standardErrorIsUnavailableBelowMinimumSamples() throws {
    #expect(RollingMean.standardError(of: [70, 71], minimumSamples: 3) == nil)
    let standardError = try #require(RollingMean.standardError(of: [1, 2, 3], minimumSamples: 3))
    #expect(abs(standardError - 1 / 3.0.squareRoot()) < 1e-12)
}

@Test func nonPositiveDaysClampToOneDayWithoutCrashing() {
    let mean = RollingMean(identifier: "rolling-mean-0d", version: 1, days: 0, minimumSamples: 2)
    #expect(mean.window == day)
    #expect(mean.summarize([point(0, 70), point(0.5, 72), point(2, 80)]).map(\.kilograms) == [71])
}
