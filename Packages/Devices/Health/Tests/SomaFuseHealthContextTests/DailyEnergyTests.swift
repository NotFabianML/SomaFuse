import Foundation
import Testing
@testable import SomaFuseHealthContext

@Suite struct DailyEnergyTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
    private let now = ISO8601DateFormatter().date(from: "2024-01-10T08:00:00Z")!

    private func days(_ values: [Double], endingBefore offset: Int = 1) -> [DailyValue] {
        let today = calendar.startOfDay(for: now)
        return values.enumerated().map { index, value in
            DailyValue(day: calendar.date(byAdding: .day, value: -(values.count - index) - offset + 1, to: today)!, value: value)
        }
    }

    @Test func sevenCompletedDaysAddToBasal() throws {
        let estimate = try #require(DailyEnergyEstimate.make(
            basalKilocalories: 1500,
            activeDays: days([100, 200, 300, 400, 500, 600, 700]),
            now: now,
            calendar: calendar
        ))
        #expect(estimate.totalKilocalories == 1900)
        #expect(estimate.daysWithData == 7)
    }

    @Test func zeroCountsAndTodayIsExcluded() throws {
        let today = DailyValue(day: calendar.startOfDay(for: now), value: 9000)
        let estimate = try #require(DailyEnergyEstimate.make(
            basalKilocalories: 1500,
            activeDays: days([0, 400]) + [today],
            now: now,
            calendar: calendar
        ))
        #expect(estimate.meanActiveKilocalories == 200)
        #expect(estimate.daysWithData == 2)
    }

    @Test func missingInputsHideTheEstimate() {
        #expect(DailyEnergyEstimate.make(basalKilocalories: 1500, activeDays: [], now: now, calendar: calendar) == nil)
        #expect(DailyEnergyEstimate.make(basalKilocalories: nil, activeDays: days([100]), now: now, calendar: calendar) == nil)
    }

    @Test func trailingWindowKeepsLocalMidnightsAcrossDaylightSaving() {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = TimeZone(identifier: "America/New_York")!
        let afterSpringForward = ISO8601DateFormatter().date(from: "2024-03-12T16:00:00Z")!
        let window = HealthWindow.trailingDays(7, endingAt: afterSpringForward, calendar: local)
        #expect(window.start == ISO8601DateFormatter().date(from: "2024-03-05T05:00:00Z"))
        #expect(window.end == ISO8601DateFormatter().date(from: "2024-03-13T04:00:00Z"))
    }
}
