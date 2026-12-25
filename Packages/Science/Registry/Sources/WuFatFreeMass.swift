import SomaFuseCore

public enum BiologicalSex: String, Hashable, Sendable {
    case female
    case male
}

public struct WuFatFreeMassInputs: Hashable, Sendable {
    public let weightKilograms: Double?
    public let heightCentimeters: Double?
    public let ageYears: Double?
    public let sex: BiologicalSex?
    public let impedanceOhms: Double?

    public init(weightKilograms: Double?, heightCentimeters: Double?, ageYears: Double?, sex: BiologicalSex?, impedanceOhms: Double?) {
        self.weightKilograms = weightKilograms
        self.heightCentimeters = heightCentimeters
        self.ageYears = ageYears
        self.sex = sex
        self.impedanceOhms = impedanceOhms
    }
}

public enum WuFatFreeMass {
    public static let ageRangeYears = 16.0...75.0
    public static let bodyMassIndexRange = 15.8...43.1

    public static func evaluate(_ inputs: WuFatFreeMassInputs) throws -> EstimateOutcome {
        var restrictions = Set<Restriction>()
        var flags = Set<QualityFlag>()

        let weight = positive(inputs.weightKilograms)
        let impedance = positive(inputs.impedanceOhms)
        let height = positive(inputs.heightCentimeters)
        if weight == nil || impedance == nil { restrictions.insert(.missingMeasurement) }
        if height == nil { restrictions.insert(.invalidHeight) }
        if inputs.ageYears == nil {
            restrictions.insert(.missingProfile)
            flags.insert(.ageNotSet)
        }
        if inputs.sex == nil {
            restrictions.insert(.missingProfile)
            flags.insert(.sexNotSet)
        }
        if let age = inputs.ageYears, !(age.isFinite && ageRangeYears.contains(age)) {
            restrictions.insert(.unsupportedModel)
            flags.insert(.ageOutOfRange)
        }
        if let weight, let height {
            let meters = height / 100
            if !bodyMassIndexRange.contains(weight / (meters * meters)) {
                restrictions.insert(.unsupportedModel)
                flags.insert(.bodyMassIndexOutOfRange)
            }
        }

        guard restrictions.isEmpty, let weight, let impedance, let height, let age = inputs.ageYears, let sex = inputs.sex else {
            return .unavailable(try UnavailableReason(restrictions: restrictions, qualityFlags: Set(flags.map(EquationRegistry.flag))))
        }
        let male = sex == .male ? 1.0 : 0.0
        let kilograms = 13.055 + 0.204 * weight + 0.394 * height * height / impedance - 0.136 * age + 8.125 * male
        return .available(Quantity(value: try Scalar(kilograms), unit: .kilogram))
    }

    private static func positive(_ value: Double?) -> Double? {
        guard let value, value.isFinite, value > 0 else { return nil }
        return value
    }
}
