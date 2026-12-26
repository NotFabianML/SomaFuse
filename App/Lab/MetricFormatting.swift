import SomaFuseCore
import SomaFuseScience
import SwiftUI

extension Metric {
    func valueText(_ value: Double, in displayUnit: DisplayUnit) -> Text {
        if self == .bodyType {
            let bodyType = Int(exactly: value.rounded()).flatMap(StockBodyType.init(rawValue:)) ?? .balanced
            return Text(bodyType.label)
        }
        let shown = isMass ? Measurement(value: value, unit: UnitMass.kilograms).displayed(in: displayUnit).value : value
        return Text(shown, format: .number.precision(.fractionLength(fractionDigits)))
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
