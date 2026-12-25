import Testing
@testable import SomaFuseScience

@Suite struct MifflinStJeorRestingEnergyTests {
    @Test(arguments: [
        (MifflinStJeorRestingEnergyInputs(weightKilograms: 80, heightCentimeters: 180, ageYears: 19, isMale: true), 1835.0),
        (MifflinStJeorRestingEnergyInputs(weightKilograms: 60, heightCentimeters: 160, ageYears: 78, isMale: false), 1049.0)
    ])
    func matchesHandComputedPublishedEquation(input: MifflinStJeorRestingEnergyInputs, expected: Double) throws {
        let result = try MifflinStJeorRestingEnergy.evaluate(input)
        #expect(abs(result.kilocaloriesPerDay - expected) < 1e-9)
    }

    @Test func rejectsAgeBelow19() {
        let input = MifflinStJeorRestingEnergyInputs(weightKilograms: 80, heightCentimeters: 180, ageYears: 18.9, isMale: true)
        #expect(throws: MifflinStJeorRestingEnergy.ValidationError.ageOutOfRange) {
            try MifflinStJeorRestingEnergy.evaluate(input)
        }
    }
}
