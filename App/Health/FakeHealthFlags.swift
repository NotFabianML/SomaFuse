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
        } + [DailyValue(day: Calendar.current.startOfDay(for: now), value: 57)]
    }

    static func sleepNights(now: Date) -> [DailyValue] {
        recentDays(60, now: now).enumerated().compactMap { offset, day in
            offset % 13 == 6 ? nil : DailyValue(day: day, value: (6 + Double((offset * 5) % 9) / 4) * 3600)
        }
    }

    static func vo2MaxSamples(now: Date) -> [QuantitySample] {
        recentDays(60, now: now).enumerated().compactMap { offset, day in
            offset % 7 == 0 ? QuantitySample(date: day, value: 42 + Double(offset % 3)) : nil
        }
    }

    static func hrvSamples(now: Date) -> [QuantitySample] {
        recentDays(60, now: now).enumerated().compactMap { offset, day in
            offset % 9 == 4 ? nil : QuantitySample(date: day, value: 35 + Double((offset * 7) % 36))
        }
    }

    static func wristTemperatureNights(now: Date) -> [DailyValue] {
        recentDays(60, now: now).enumerated().compactMap { offset, day in
            offset % 11 == 5 ? nil : DailyValue(day: day, value: 36.1 + Double(offset % 7 - 3) * 0.1)
        }
    }

    private static func recentDays(_ count: Int, now: Date) -> [Date] {
        let window = HealthWindow.trailingDays(count - 1, endingAt: now, calendar: .current)
        return (0..<count).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: window.start) }
    }
}
#endif
