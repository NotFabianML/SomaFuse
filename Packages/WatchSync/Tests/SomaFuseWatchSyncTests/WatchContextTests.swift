import Foundation
import Testing
@testable import SomaFuseWatchSync

@Test func summaryRoundTripsWithOnlyAllowedFields() throws {
    let summary = WatchSummary(kilograms: 71, date: Date(timeIntervalSince1970: 1_800_000_000), previousKilograms: 72, unit: .pound)
    let dictionary = WatchContext.summary(summary).dictionary
    #expect(Set(dictionary.keys) == ["schemaVersion", "kg", "date", "previousKg", "unit"])
    #expect(WatchContext(dictionary) == .summary(summary))
    let change = try #require(summary.change)
    #expect(abs(change.converted(to: .kilograms).value + 1) < 1e-9)
}

@Test func clearAndInvalidContexts() {
    #expect(Set(WatchContext.cleared.dictionary.keys) == ["schemaVersion"])
    #expect(WatchContext(WatchContext.cleared.dictionary) == .cleared)
    #expect(WatchContext(["schemaVersion": 99]) == nil)
    #expect(WatchContext(["schemaVersion": 1, "kg": 71.0]) == nil)
    #expect(WatchContext([:]) == nil)
}
