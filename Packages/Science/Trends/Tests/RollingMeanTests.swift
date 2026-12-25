import Foundation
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
