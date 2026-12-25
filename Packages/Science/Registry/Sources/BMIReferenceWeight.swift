import SomaFuseCore

public struct BMIReferenceWeightInputs: Hashable, Sendable {
    public let heightCentimeters: Double?

    public init(heightCentimeters: Double?) {
        self.heightCentimeters = heightCentimeters
    }
}

public enum BMIReferenceWeight {
    public enum ValidationError: Error {
        case missingInput
        case invalidHeight
        case nonFiniteResult
    }

    public static func evaluate(_ inputs: BMIReferenceWeightInputs) throws(ValidationError) -> Quantity {
        guard let height = inputs.heightCentimeters else { throw .missingInput }
        guard height.isFinite, height > 0 else { throw .invalidHeight }

        let heightMeters = height / 100
        guard let kilograms = try? Scalar(22 * (heightMeters * heightMeters)) else { throw .nonFiniteResult }
        return Quantity(value: kilograms, unit: .kilogram)
    }
}
