import Foundation

public enum WatchUnit: String, Sendable, CaseIterable {
    case kilogram
    case pound
    case jin

    public var mass: UnitMass {
        switch self {
        case .kilogram: .kilograms
        case .pound: .pounds
        case .jin: UnitMass(symbol: "jin", converter: UnitConverterLinear(coefficient: 0.5))
        }
    }
}

public struct WatchSummary: Equatable, Sendable {
    public var kilograms: Double
    public var date: Date
    public var previousKilograms: Double?
    public var unit: WatchUnit

    public init(kilograms: Double, date: Date, previousKilograms: Double?, unit: WatchUnit) {
        self.kilograms = kilograms
        self.date = date
        self.previousKilograms = previousKilograms
        self.unit = unit
    }

    public var weight: Measurement<UnitMass> {
        Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unit.mass)
    }

    public var change: Measurement<UnitMass>? {
        previousKilograms.map { Measurement(value: kilograms - $0, unit: UnitMass.kilograms).converted(to: unit.mass) }
    }
}

public enum WatchContext: Equatable, Sendable {
    case cleared
    case summary(WatchSummary)

    public static let schemaVersion = 1

    private enum Key {
        static let schema = "schemaVersion"
        static let kilograms = "kg"
        static let date = "date"
        static let previousKilograms = "previousKg"
        static let unit = "unit"
    }

    public init?(_ dictionary: [String: Any]) {
        guard let schema = dictionary[Key.schema] as? Int, (1...Self.schemaVersion).contains(schema) else { return nil }
        guard dictionary.count > 1 else {
            self = .cleared
            return
        }
        guard let kilograms = dictionary[Key.kilograms] as? Double,
              let date = dictionary[Key.date] as? Date,
              let unit = (dictionary[Key.unit] as? String).flatMap(WatchUnit.init(rawValue:)),
              kilograms.isFinite, kilograms > 0
        else { return nil }
        let previous = (dictionary[Key.previousKilograms] as? Double).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        self = .summary(WatchSummary(kilograms: kilograms, date: date, previousKilograms: previous, unit: unit))
    }

    public var dictionary: [String: Any] {
        var values: [String: Any] = [Key.schema: Self.schemaVersion]
        if case .summary(let summary) = self {
            values[Key.kilograms] = summary.kilograms
            values[Key.date] = summary.date
            values[Key.unit] = summary.unit.rawValue
            values[Key.previousKilograms] = summary.previousKilograms
        }
        return values
    }
}
