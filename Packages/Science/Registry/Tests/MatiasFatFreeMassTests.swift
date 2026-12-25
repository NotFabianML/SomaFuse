import Testing
import SomaFuseCore
@testable import SomaFuseScience

@Suite struct MatiasFatFreeMassTests {
    @Test(arguments: [
        (MatiasFatFreeMassInputs(heightCentimeters: 180, ageYears: 18, isMale: true, resistanceOhms: 540, weightKilograms: 80), 64.821),
        (MatiasFatFreeMassInputs(heightCentimeters: 160, ageYears: 40, isMale: false, resistanceOhms: 512, weightKilograms: 60), 45.589)
    ])
    func matchesHandComputedPublishedEquation(input: MatiasFatFreeMassInputs, expected: Double) throws {
        let result = try MatiasFatFreeMass.evaluate(input)
        #expect(result.unit == .kilogram)
        #expect(abs(result.value.value - expected) < 1e-9)
    }

    @Test func rejectsAgeAbove40() {
        let input = MatiasFatFreeMassInputs(heightCentimeters: 160, ageYears: 40.1, isMale: false, resistanceOhms: 512, weightKilograms: 60)
        #expect(throws: MatiasFatFreeMass.ValidationError.ageOutOfRange) {
            try MatiasFatFreeMass.evaluate(input)
        }
    }
}
