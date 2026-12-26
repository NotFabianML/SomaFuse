import Foundation
import SomaFuseHealthContext
import SomaFuseTrends

struct ReadingContextInputs: Equatable {
    let id: UUID
    let capturedAt: Date
    let sleepNights: [DailyValue]
    let hrvSamples: [QuantitySample]
    let wristTemperatureNights: [DailyValue]
    let restingHeartRateDays: [DailyValue]

    init(reading: Reading, health: HealthConnection) {
        id = reading.id
        capturedAt = reading.capturedAt
        sleepNights = health.sleepNights
        hrvSamples = health.hrvSamples
        wristTemperatureNights = health.wristTemperatureNights
        restingHeartRateDays = health.restingHeartRateDays
    }
}

struct ReadingContext: Equatable {
    let sleep: TimeInterval?
    let hrv: Double?
    let restingHeartRate: Double?
    let temperatureDeviation: Double?

    var isEmpty: Bool { sleep == nil && hrv == nil && restingHeartRate == nil && temperatureDeviation == nil }

    init(_ inputs: ReadingContextInputs, calendar: Calendar = .current) {
        let day = calendar.startOfDay(for: inputs.capturedAt)
        sleep = inputs.sleepNights.first { $0.day == day && $0.value > 0 }?.value
        hrv = WeighInContext.hrv(
            samples: inputs.hrvSamples.map { ContextValueSample(start: $0.date, end: $0.date, value: $0.value) },
            weighIn: inputs.capturedAt,
            calendar: calendar
        )?.value
        let resting = inputs.restingHeartRateDays.filter { calendar.startOfDay(for: $0.day) == day }
        restingHeartRate = resting.isEmpty ? nil : resting.reduce(0) { $0 + $1.value } / Double(resting.count)
        temperatureDeviation = WeighInContext.wristTemperatureDeviation(
            samples: inputs.wristTemperatureNights.map { ContextValueSample(start: $0.day, end: $0.day, value: $0.value) },
            weighIn: inputs.capturedAt,
            calendar: calendar
        )?.deviationCelsius
    }
}
