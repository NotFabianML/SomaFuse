import SomaFuseCore

public struct MatiasFatFreeMassInputs: Hashable, Sendable {
    public let heightCentimeters: Double?
    public let ageYears: Double?
    public let isMale: Bool?
    public let resistanceOhms: Double?
    public let weightKilograms: Double?

    public init(
        heightCentimeters: Double?, ageYears: Double?, isMale: Bool?, resistanceOhms: Double?, weightKilograms: Double?
    ) {
        self.heightCentimeters = heightCentimeters
        self.ageYears = ageYears
        self.isMale = isMale
        self.resistanceOhms = resistanceOhms
        self.weightKilograms = weightKilograms
    }
}

public enum MatiasFatFreeMass {
    public static let ageRangeYears = 18.0...40.0

    public enum ValidationError: Error {
        case missingInput
        case invalidHeight
        case invalidResistance
        case invalidWeight
        case ageOutOfRange
        case nonFiniteResult
    }

    public static func evaluate(_ inputs: MatiasFatFreeMassInputs) throws(ValidationError) -> Quantity {
        guard let height = inputs.heightCentimeters, let age = inputs.ageYears,
              let isMale = inputs.isMale, let resistance = inputs.resistanceOhms,
              let weight = inputs.weightKilograms else {
            throw .missingInput
        }
        guard height.isFinite, height > 0 else { throw .invalidHeight }
        guard resistance.isFinite, resistance > 0 else { throw .invalidResistance }
        guard weight.isFinite, weight > 0 else { throw .invalidWeight }
        guard ageRangeYears.contains(age) else { throw .ageOutOfRange }

        let male = isMale ? 1.0 : 0.0
        let kilograms = -2.261 + 0.327 * (height * height / resistance) + 0.525 * weight + 5.462 * male
        guard let value = try? Scalar(kilograms) else { throw .nonFiniteResult }
        return Quantity(value: value, unit: .kilogram)
    }
}
