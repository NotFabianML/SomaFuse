import Foundation

public struct EnergyBalanceIndicator: Hashable, Sendable {
    public static let version = "energy-balance-weight-trend-1"

    public enum UnavailableReason: Error, Hashable, Sendable {
        case insufficientWeighIns(additionalWeighIns: Int, additionalDistinctDays: Int, additionalSpanDays: Int)
        case insufficientTrend
    }

    public let firstDay: Date
    public let lastDay: Date
    public let windowDays: Int
    public let weighInCount: Int
    public let slopeKilogramsPerWeek: Double
    public let kilocaloriesPerDay: Double

    public static func make(
        confirmedWeights: [TrendPoint], calendar: Calendar
    ) -> Result<Self, UnavailableReason> {
        let weightsByDay = Dictionary(grouping: confirmedWeights.filter {
            $0.kilograms.isFinite && $0.kilograms > 0 && $0.date.timeIntervalSinceReferenceDate.isFinite
        }) { calendar.startOfDay(for: $0.date) }
        guard let lastDay = weightsByDay.keys.max() else {
            return .failure(.insufficientWeighIns(
                additionalWeighIns: 10, additionalDistinctDays: 10, additionalSpanDays: 14
            ))
        }

        var shortfall: UnavailableReason = .insufficientTrend
        for windowDays in 14...28 {
            guard let firstDay = calendar.date(byAdding: .day, value: 1 - windowDays, to: lastDay) else {
                return .failure(.insufficientTrend)
            }
            let daysInWindow = weightsByDay.filter { $0.key >= firstDay }
            let weighInCount = daysInWindow.values.reduce(0) { $0 + $1.count }
            let oldestDay = daysInWindow.keys.min() ?? lastDay
            let span = (calendar.dateComponents([.day], from: oldestDay, to: lastDay).day ?? 0) + 1
            guard weighInCount >= 10, daysInWindow.count >= 10, span >= 14 else {
                shortfall = .insufficientWeighIns(
                    additionalWeighIns: max(0, 10 - weighInCount),
                    additionalDistinctDays: max(0, 10 - daysInWindow.count),
                    additionalSpanDays: max(0, 14 - span)
                )
                continue
            }

            guard let lookback = calendar.date(byAdding: .day, value: -6, to: firstDay) else {
                return .failure(.insufficientTrend)
            }
            let dailyWeights = weightsByDay.filter { $0.key >= lookback }.flatMap { day, points in
                points.map { (date: day, value: $0.kilograms) }
            }
            let trend = RollingMean.sevenDay.dailyWindows(dailyWeights, calendar: calendar)
                .filter { $0.date >= firstDay }
                .compactMap { point -> (day: Double, weight: Double)? in
                    guard let offset = calendar.dateComponents([.day], from: firstDay, to: point.date).day else {
                        return nil
                    }
                    return (Double(offset), point.mean)
                }
            guard let slope = slopeKilogramsPerDay(trend) else { return .failure(.insufficientTrend) }
            let balance = slope * 7_700
            guard balance.isFinite else { return .failure(.insufficientTrend) }
            return .success(Self(
                firstDay: firstDay, lastDay: lastDay, windowDays: windowDays, weighInCount: weighInCount,
                slopeKilogramsPerWeek: slope * 7, kilocaloriesPerDay: balance
            ))
        }
        return .failure(shortfall)
    }

    private static func slopeKilogramsPerDay(_ trend: [(day: Double, weight: Double)]) -> Double? {
        guard trend.count >= 2 else { return nil }
        let count = Double(trend.count)
        let meanDay = trend.reduce(0) { $0 + $1.day } / count
        let meanWeight = trend.reduce(0) { $0 + $1.weight } / count
        var crossProduct = 0.0
        var daySquares = 0.0
        for point in trend {
            let day = point.day - meanDay
            crossProduct += day * (point.weight - meanWeight)
            daySquares += day * day
        }
        return crossProduct / daySquares
    }
}
