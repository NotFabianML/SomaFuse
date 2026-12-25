public struct MifflinStJeorRestingEnergyInputs: Hashable, Sendable {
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

public struct MifflinStJeorRestingEnergyResult: Hashable, Sendable {
    public let kilocaloriesPerDay: Double
}

public enum MifflinStJeorRestingEnergy {
    public static let ageRangeYears = 19.0...78.0

    public enum ValidationError: Error {
        case missingInput
        case invalidWeight
        case invalidHeight
        case ageOutOfRange
        case nonFiniteResult
    }

    public static func evaluate(_ inputs: MifflinStJeorRestingEnergyInputs) throws(ValidationError) -> MifflinStJeorRestingEnergyResult {
        guard let weight = inputs.weightKilograms, let height = inputs.heightCentimeters,
              let age = inputs.ageYears, let isMale = inputs.isMale else {
            throw .missingInput
        }
        guard weight.isFinite, weight > 0 else { throw .invalidWeight }
        guard height.isFinite, height > 0 else { throw .invalidHeight }
        guard ageRangeYears.contains(age) else { throw .ageOutOfRange }

        let kilocaloriesPerDay = 10 * weight + 6.25 * height - 5 * age + (isMale ? 5 : -161)
        guard kilocaloriesPerDay.isFinite else { throw .nonFiniteResult }
        return MifflinStJeorRestingEnergyResult(kilocaloriesPerDay: kilocaloriesPerDay)
    }
}
