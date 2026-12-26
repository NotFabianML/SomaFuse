import Foundation
import SomaFuseTrends
import Testing

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    return calendar
}()

private func date(_ day: Int, _ hour: Int = 8, month: Int = 3) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
}

@Test func vo2KeepsPrecisionAndBreaksTiesWithEarlierSample() throws {
    let earlier = VO2MaxSample(date: date(17), millilitersPerKilogramPerMinute: 40.03)
    let later = VO2MaxSample(date: date(23), millilitersPerKilogramPerMinute: 45)
    let estimate = try #require(FFMNormalizedVO2Max.make(
        samples: [later, earlier], weighIn: date(20), weightKilograms: 80, fatFreeMassKilograms: 64,
        calendar: calendar
    ))
    #expect(estimate.sample == earlier)
    #expect(estimate.sampleAgeDays == 3)
    #expect(abs(estimate.millilitersPerKilogramFFMPerMinute - 50.0375) < 1e-10)
    #expect(estimate.roundedMillilitersPerKilogramFFMPerMinute == 50)
}

@Test func vo2CalendarLimitAndInvalidInputs() {
    let sample = VO2MaxSample(date: date(1), millilitersPerKilogramPerMinute: 40)
    func estimate(_ samples: [VO2MaxSample], day: Int = 15, weight: Double? = 80, ffm: Double? = 64)
        -> FFMNormalizedVO2Max? {
        FFMNormalizedVO2Max.make(
            samples: samples, weighIn: date(day), weightKilograms: weight, fatFreeMassKilograms: ffm,
            calendar: calendar
        )
    }
    #expect(estimate([sample])?.sampleAgeDays == 14)
    #expect(estimate([sample], day: 16) == nil)
    #expect(estimate([]) == nil)
    #expect(estimate([sample], weight: nil) == nil)
    #expect(estimate([sample], ffm: nil) == nil)
    #expect(estimate([sample], ffm: .infinity) == nil)
    #expect(estimate([sample], ffm: 0) == nil)
    #expect(estimate([sample], ffm: 81) == nil)
    #expect(estimate([.init(date: date(15), millilitersPerKilogramPerMinute: .nan)]) == nil)
    let future = VO2MaxSample(date: date(20), millilitersPerKilogramPerMinute: 40)
    #expect(estimate([future])?.sample == future)
    #expect(FFMNormalizedVO2Max.make(
        samples: [future], weighIn: date(15), weightKilograms: 80, fatFreeMassKilograms: 64,
        calendar: calendar, asOf: date(18)
    ) == nil)
}

private func weights(_ days: [Int]) -> [TrendPoint] {
    days.map { TrendPoint(date: date($0), kilograms: 80 - Double($0) * 0.05) }
}

@Test func energyUsesDailyRollingSlopeAcrossDST() throws {
    let result = try EnergyBalanceIndicator.make(
        confirmedWeights: weights(Array(1...20)), calendar: calendar
    ).get()
    #expect(result.windowDays == 14)
    #expect(result.weighInCount == 14)
    #expect(abs(result.kilocaloriesPerDay - (-385)) < 1e-8)
    #expect(abs(result.slopeKilogramsPerWeek - (-0.35)) < 1e-10)

    let outlier = TrendPoint(date: date(20), kilograms: 86)
    let withOutlier = try EnergyBalanceIndicator.make(
        confirmedWeights: weights(Array(1...19)) + [outlier], calendar: calendar
    ).get()
    #expect(abs(withOutlier.kilocaloriesPerDay - (-165)) < 1e-8)
}

@Test func energyExtendsOnlyUntilGatePassesAndReportsShortfalls() throws {
    let sparse = weights(Array(1...9) + [28])
    let result = try EnergyBalanceIndicator.make(confirmedWeights: sparse, calendar: calendar).get()
    #expect(result.windowDays == 28)
    #expect(EnergyBalanceIndicator.make(confirmedWeights: weights(Array(2...10) + [30]), calendar: calendar) ==
        .failure(.insufficientWeighIns(additionalWeighIns: 1, additionalDistinctDays: 1, additionalSpanDays: 0)))
    #expect(EnergyBalanceIndicator.make(confirmedWeights: weights(Array(1...8) + [20, 20]), calendar: calendar) ==
        .failure(.insufficientWeighIns(additionalWeighIns: 0, additionalDistinctDays: 1, additionalSpanDays: 0)))
    #expect(EnergyBalanceIndicator.make(confirmedWeights: weights(Array(1...9) + [13]), calendar: calendar) ==
        .failure(.insufficientWeighIns(additionalWeighIns: 0, additionalDistinctDays: 0, additionalSpanDays: 1)))
    #expect(EnergyBalanceIndicator.make(confirmedWeights: [], calendar: calendar) ==
        .failure(.insufficientWeighIns(additionalWeighIns: 10, additionalDistinctDays: 10, additionalSpanDays: 14)))
}

@Test func sleepMergesClipsAndUsesTheNightEndingOnWeighInDay() throws {
    let samples = [
        SleepSample(start: date(7, 22), end: date(8, 4)),
        SleepSample(start: date(8, 3), end: date(8, 9)),
        SleepSample(start: date(7, 14), end: date(8, 8), sourceIdentifier: "self"),
        SleepSample(start: date(8, 13), end: date(8, 15))
    ]
    let duration = try #require(WeighInContext.sleep(
        samples: samples, weighIn: date(8), calendar: calendar, excludedSources: ["self"]
    ))
    #expect(duration == 32_400.0)
    #expect(WeighInContext.sleep(samples: [], weighIn: date(8), calendar: calendar) == nil)
}

@Test func hrvUsesLatestCompletedSampleWithin24Hours() {
    let boundary = ContextValueSample(start: date(7, 7), end: date(7, 7), value: 32)
    let latest = ContextValueSample(start: date(8, 5), end: date(8, 6), value: 40)
    let inProgress = ContextValueSample(start: date(8, 7), end: date(8, 9), value: 50)
    let old = ContextValueSample(start: date(7, 6), end: date(7, 6), value: 20)
    #expect(WeighInContext.hrv(samples: [latest, inProgress, boundary], weighIn: date(8), calendar: calendar) == latest)
    #expect(WeighInContext.hrv(samples: [boundary], weighIn: date(8), calendar: calendar) == boundary)
    #expect(WeighInContext.hrv(samples: [old], weighIn: date(8), calendar: calendar) == nil)
}

@Test func wristTemperatureNeedsFiveDistinctPriorNightsWithin14Days() throws {
    let current = ContextValueSample(start: date(19, 22), end: date(20, 6), value: 36)
    let baseline = [6, 10, 11, 13, 17].map {
        ContextValueSample(start: date($0, 5), end: date($0, 6), value: 35)
    }
    let old = ContextValueSample(start: date(5, 5), end: date(5, 6), value: 39)
    let result = try #require(WeighInContext.wristTemperatureDeviation(
        samples: [current, old] + baseline, weighIn: date(20), calendar: calendar
    ))
    #expect(result.sample == current)
    #expect(result.baselineNightCount == 5)
    #expect(result.baselineSamples == baseline)
    #expect(result.deviationCelsius == 1)
    #expect(WeighInContext.wristTemperatureDeviation(
        samples: [current, old, baseline[0]] + baseline.dropLast(), weighIn: date(20), calendar: calendar
    ) == nil)
    #expect(WeighInContext.wristTemperatureDeviation(
        samples: baseline, weighIn: date(20), calendar: calendar
    ) == nil)
}
