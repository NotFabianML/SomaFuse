import Foundation

public struct DailyValue: Equatable, Sendable {
    public let day: Date
    public let value: Double

    public init(day: Date, value: Double) {
        self.day = day
        self.value = value
    }
}

public struct QuantitySample: Equatable, Sendable {
    public let date: Date
    public let value: Double
    public let start: Date
    public let timeZone: TimeZone?

    public init(date: Date, value: Double, start: Date? = nil, timeZone: TimeZone? = nil) {
        self.date = date
        self.value = value
        self.start = start ?? date
        self.timeZone = timeZone
    }
}

public enum HealthWindow {
    public static func trailingDays(_ days: Int, endingAt now: Date, calendar: Calendar) -> DateInterval {
        let today = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let start = calendar.date(byAdding: .day, value: -days, to: today) ?? today
        return DateInterval(start: start, end: end)
    }
}

public struct DailyEnergyEstimate: Equatable, Sendable {
    public static let version = "daily-energy-1"
    public static let windowDays = 7

    public let basalKilocalories: Double
    public let meanActiveKilocalories: Double
    public let daysWithData: Int

    public var totalKilocalories: Double { basalKilocalories + meanActiveKilocalories }

    public static func window(before now: Date, calendar: Calendar) -> DateInterval {
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -windowDays, to: today) ?? today
        return DateInterval(start: start, end: today)
    }

    public static func make(
        basalKilocalories: Double?,
        activeDays: [DailyValue],
        now: Date,
        calendar: Calendar
    ) -> DailyEnergyEstimate? {
        guard let basalKilocalories, basalKilocalories.isFinite else { return nil }
        let window = window(before: now, calendar: calendar)
        let totals = Dictionary(
            activeDays
                .filter { $0.value.isFinite && $0.day >= window.start && $0.day < window.end }
                .map { (calendar.startOfDay(for: $0.day), $0.value) },
            uniquingKeysWith: { _, latest in latest }
        )
        guard !totals.isEmpty else { return nil }
        return DailyEnergyEstimate(
            basalKilocalories: basalKilocalories,
            meanActiveKilocalories: totals.values.reduce(0, +) / Double(totals.count),
            daysWithData: totals.count
        )
    }
}
