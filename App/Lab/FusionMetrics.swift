import Foundation
import SomaFuseHealthContext
import SomaFuseTrends

struct FusionInputs: Equatable {
    let vo2Samples: [QuantitySample]
    let weighIn: Date?
    let weightKilograms: Double?
    let fatFreeMassKilograms: Double?
    let fatFreeMassModel: String?
    let weights: [TrendPoint]
}

enum VO2PerFFM: Equatable {
    case value(FFMNormalizedVO2Max, fatFreeMassModel: String)
    case needsFatFreeMass
    case needsVO2Max(nearestDays: Int)
}

struct FusionMetrics {
    let vo2: VO2PerFFM?
    let energy: Result<EnergyBalanceIndicator, EnergyBalanceIndicator.UnavailableReason>

    init(_ inputs: FusionInputs, calendar: Calendar = .current, now: Date = .now) {
        energy = EnergyBalanceIndicator.make(confirmedWeights: inputs.weights, calendar: calendar)
        vo2 = Self.vo2(inputs, calendar: calendar, now: now)
    }

    private static func vo2(_ inputs: FusionInputs, calendar: Calendar, now: Date) -> VO2PerFFM? {
        guard let weighIn = inputs.weighIn, !inputs.vo2Samples.isEmpty else { return nil }
        guard let model = inputs.fatFreeMassModel else { return .needsFatFreeMass }
        let samples = inputs.vo2Samples.map {
            VO2MaxSample(date: $0.date, millilitersPerKilogramPerMinute: $0.value)
        }
        if let result = FFMNormalizedVO2Max.make(
            samples: samples,
            weighIn: weighIn,
            weightKilograms: inputs.weightKilograms,
            fatFreeMassKilograms: inputs.fatFreeMassKilograms,
            calendar: calendar,
            asOf: now
        ) {
            return .value(result, fatFreeMassModel: model)
        }
        let day = calendar.startOfDay(for: weighIn)
        let nearest = inputs.vo2Samples.compactMap {
            calendar.dateComponents([.day], from: day, to: calendar.startOfDay(for: $0.date)).day.map(abs)
        }.min()
        return nearest.map { .needsVO2Max(nearestDays: $0) }
    }
}
