import SomaFuseCore
import SomaFuseScience
import SwiftUI

enum PreferredDirection {
    case up
    case down
    case neutral
}

extension Metric {
    var preferredDirection: PreferredDirection {
        switch self {
        case .skeletalMuscleMass, .muscleMass, .fatFreeMass, .leanBodyMass, .totalBodyWater, .bodyWaterPercentage,
             .boneMass, .proteinPercentage, .restingEnergy: .up
        case .bodyFatPercentage, .fatMass, .visceralFatLevel: .down
        default: .neutral
        }
    }

    func valueText(_ value: Double, in displayUnit: DisplayUnit) -> Text {
        if self == .bodyType {
            let bodyType = Int(exactly: value.rounded()).flatMap(StockBodyType.init(rawValue:)) ?? .balanced
            return Text(bodyType.label)
        }
        return Text(displayValue(value, in: displayUnit), format: .number.precision(.fractionLength(fractionDigits)))
    }

    func displayValue(_ value: Double, in displayUnit: DisplayUnit) -> Double {
        isMass ? Measurement(value: value, unit: UnitMass.kilograms).displayed(in: displayUnit).value : value
    }

    func unitLabel(in displayUnit: DisplayUnit) -> String? {
        guard self != .bodyType else { return nil }
        return isMass ? displayUnit.mass.symbol : String(localized: unit)
    }

    private var isMass: Bool {
        switch self {
        case .weight, .fatFreeMass, .fatMass, .muscleMass, .skeletalMuscleMass, .referenceWeight, .boneMass, .leanBodyMass: true
        default: false
        }
    }
}
