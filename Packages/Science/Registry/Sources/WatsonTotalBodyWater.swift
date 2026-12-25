import SomaFuseCore

public struct WatsonTotalBodyWaterInputs: Hashable, Sendable {
    public let weightKilograms: Double?
    public let heightCentimeters: Double?
    public let ageYears: Double?
    public let isMale: Bool?

    public init(weightKilograms: Double?, heightCentimeters: Double?, ageYears: Double?, isMale: Bool?) {
        self.weightKilograms = weightKilograms
        self.heightCentimeters = heightCentimeters
        self.ageYears = ageYears
        self.isMale = isMale
    }
}

public enum WatsonTotalBodyWater {
    public static let ageRangeYears = 18.0...

    public enum ValidationError: Error {
        case missingInput
        case invalidWeight
        case invalidHeight
        case ageOutOfRange
        case nonFiniteResult
    }

    public static func evaluate(_ inputs: WatsonTotalBodyWaterInputs) throws(ValidationError) -> Quantity {
        guard let weight = inputs.weightKilograms, let height = inputs.heightCentimeters,
              let age = inputs.ageYears, let isMale = inputs.isMale else {
            throw .missingInput
        }
        guard weight.isFinite, weight > 0 else { throw .invalidWeight }
        guard height.isFinite, height > 0 else { throw .invalidHeight }
        guard ageRangeYears.contains(age) else { throw .ageOutOfRange }

        let liters = isMale
            ? 2.447 - 0.09516 * age + 0.1074 * height + 0.3362 * weight
            : -2.097 + 0.1069 * height + 0.2466 * weight
        let waterDensityKilogramsPerLiter = 1.0
        guard let kilograms = try? Scalar(liters * waterDensityKilogramsPerLiter) else { throw .nonFiniteResult }
        return Quantity(value: kilograms, unit: .kilogram)
    }
}
