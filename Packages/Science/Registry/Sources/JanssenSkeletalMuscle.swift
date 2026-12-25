import SomaFuseCore

public struct JanssenSkeletalMuscleInputs: Hashable, Sendable {
    public let heightCentimeters: Double?
    public let ageYears: Double?
    public let isMale: Bool?
    public let resistanceOhms: Double?

    public init(heightCentimeters: Double?, ageYears: Double?, isMale: Bool?, resistanceOhms: Double?) {
        self.heightCentimeters = heightCentimeters
        self.ageYears = ageYears
        self.isMale = isMale
        self.resistanceOhms = resistanceOhms
    }
}

public enum JanssenSkeletalMuscle {
    public static let ageRangeYears = 18.0...86.0

    public enum ValidationError: Error {
        case missingInput
        case invalidHeight
        case invalidResistance
        case ageOutOfRange
        case nonFiniteResult
    }

    public static func evaluate(_ inputs: JanssenSkeletalMuscleInputs) throws(ValidationError) -> Quantity {
        guard let height = inputs.heightCentimeters, let age = inputs.ageYears,
              let isMale = inputs.isMale, let resistance = inputs.resistanceOhms else {
            throw .missingInput
        }
        guard height.isFinite, height > 0 else { throw .invalidHeight }
        guard resistance.isFinite, resistance > 0 else { throw .invalidResistance }
        guard ageRangeYears.contains(age) else { throw .ageOutOfRange }

        let male = isMale ? 1.0 : 0.0
        let kilograms = height * height / resistance * 0.401 + male * 3.825 - age * 0.071 + 5.102
        guard let value = try? Scalar(kilograms) else { throw .nonFiniteResult }
        return Quantity(value: value, unit: .kilogram)
    }
}
