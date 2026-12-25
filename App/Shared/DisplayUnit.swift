import Foundation
import SomaFuseCore
import SwiftUI

enum DisplayUnit: String, CaseIterable, Identifiable {
    case kilogram
    case pound
    case jin

    static let storageKey = "displayUnit"

    static var localeDefault: DisplayUnit {
        Locale.current.measurementSystem == .us ? .pound : .kilogram
    }

    var id: Self { self }

    var measurementUnit: MeasurementUnit {
        switch self {
        case .kilogram: .kilogram
        case .pound: .pound
        case .jin: .jin
        }
    }

    var mass: UnitMass { measurementUnit.mass ?? .kilograms }

    var label: LocalizedStringResource {
        switch self {
        case .kilogram: "Kilograms"
        case .pound: "Pounds"
        case .jin: "Jin"
        }
    }
}

extension EnvironmentValues {
    @Entry var displayUnit = DisplayUnit.kilogram
}

extension Measurement where UnitType == UnitMass {
    func displayed(in unit: DisplayUnit) -> Measurement<UnitMass> {
        converted(to: unit.mass)
    }
}

enum ImperialHeight {
    static let centimetersPerInch = 2.54
    static let inchesPerFoot = 12.0

    static func centimeters(feet: Double, inches: Double) -> Double {
        (feet * inchesPerFoot + inches) * centimetersPerInch
    }

    static func split(centimeters: Double) -> (feet: Double, inches: Double) {
        let tenthsOfInch = (centimeters / centimetersPerInch * 10).rounded()
        let tenthsPerFoot = inchesPerFoot * 10
        let feet = (tenthsOfInch / tenthsPerFoot).rounded(.down)
        return (feet, (tenthsOfInch - feet * tenthsPerFoot) / 10)
    }
}

struct HeightText: View {
    let centimeters: Double
    @Environment(\.displayUnit) private var displayUnit
    @Environment(\.locale) private var locale

    var body: some View {
        if displayUnit == .pound {
            let parts = ImperialHeight.split(centimeters: centimeters)
            Text(verbatim: "\(format(parts.feet, .feet)) \(format(parts.inches, .inches))")
        } else {
            Text(Measurement(value: centimeters, unit: UnitLength.centimeters), format: .measurement(width: .abbreviated, usage: .asProvided))
        }
    }

    private func format(_ value: Double, _ unit: UnitLength) -> String {
        Measurement(value: value, unit: unit)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1))).locale(locale))
    }
}
