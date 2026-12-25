import Foundation
import SomaFuseCore

extension MeasurementUnit {
    static let manualWeightUnits: [MeasurementUnit] = [.kilogram, .pound, .jin]

    var mass: UnitMass? {
        switch self {
        case .kilogram: .kilograms
        case .pound: .pounds
        case .jin: UnitMass(symbol: "jin", converter: UnitConverterLinear(coefficient: MeasurementUnit.kilogramsPerJin))
        default: nil
        }
    }
}

extension UnitMass {
    func name(_ style: Formatter.UnitStyle, locale: Locale) -> String {
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.unitStyle = style
        return formatter.string(from: self)
    }
}

extension FormatStyle where Self == Measurement<UnitMass>.FormatStyle {
    static func reading(_ width: Measurement<UnitMass>.FormatStyle.UnitWidth, signed: Bool = false) -> Self {
        let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2))
        return .measurement(width: width, usage: .asProvided, numberFormatStyle: signed ? number.sign(strategy: .always()) : number)
    }
}

extension Origin {
    var label: LocalizedStringResource {
        switch self {
        case .measured: "Scale"
        case .manual: "Manual entry"
        case .imported: "Imported"
        }
    }

    var systemImage: String {
        switch self {
        case .measured: "scalemass"
        case .manual: "square.and.pencil"
        case .imported: "square.and.arrow.down"
        }
    }
}
