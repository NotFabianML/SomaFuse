import Foundation
import Testing
@testable import SomaFuseWatchSync

@Test func daysSinceCountsLocalCalendarDays() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Costa_Rica"))
    let reading = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 23, minute: 30)))
    let sameDay = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 23, minute: 59)))
    let nextMorning = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 11, hour: 0, minute: 5)))
    let twoDaysLater = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 12, hour: 8)))
    #expect(LastWeighIn.days(since: reading, now: sameDay, calendar: calendar) == 0)
    #expect(LastWeighIn.days(since: reading, now: nextMorning, calendar: calendar) == 1)
    #expect(LastWeighIn.days(since: reading, now: twoDaysLater, calendar: calendar) == 2)
    #expect(LastWeighIn.days(since: twoDaysLater, now: reading, calendar: calendar) == 0)
}

@Test func storeReportsChangesAndClears() throws {
    let suite = "LastWeighInTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    #expect(LastWeighIn.store(date, in: defaults))
    #expect(!LastWeighIn.store(date, in: defaults))
    #expect(LastWeighIn.date(in: defaults) == date)
    #expect(LastWeighIn.store(nil, in: defaults))
    #expect(LastWeighIn.date(in: defaults) == nil)
    #expect(!LastWeighIn.store(nil, in: defaults))
}
