#if DEBUG
import Foundation
import SomaFuseHealthContext

enum FakeHealthFlags {
    static var isRequested: Bool { ProcessInfo.processInfo.environment["SOMAFUSE_FAKE_HEALTH"] == "1" }

    static func flags(for readings: [(id: UUID, capturedAt: Date)]) -> (workout: Set<UUID>, shortSleep: Set<UUID>) {
        let newestFirst = readings.sorted { $0.capturedAt > $1.capturedAt }.map(\.id)
        return (Set(newestFirst.prefix(1)), Set(newestFirst.dropFirst().prefix(1)))
    }

    static func activeEnergyDays(now: Date) -> [DailyValue] {
        let window = DailyEnergyEstimate.window(before: now, calendar: .current)
        return (0..<DailyEnergyEstimate.windowDays).compactMap { offset in
            Calendar.current.date(byAdding: .day, value: offset, to: window.start)
                .map { DailyValue(day: $0, value: Double(offset + 1) * 100) }
        }
    }

    static func restingHeartRateDays(now: Date) -> [DailyValue] {
        activeEnergyDays(now: now).enumerated().compactMap { offset, day in
            offset == 3 ? nil : DailyValue(day: day.day, value: 58 + Double(offset))
        }
    }
}
#endif
