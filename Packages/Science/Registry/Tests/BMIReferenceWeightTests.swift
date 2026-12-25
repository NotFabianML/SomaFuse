import Testing
import SomaFuseCore
@testable import SomaFuseScience

@Suite struct BMIReferenceWeightTests {
    @Test(arguments: [
        (BMIReferenceWeightInputs(heightCentimeters: 180), 71.28),
        (BMIReferenceWeightInputs(heightCentimeters: 160), 56.32)
    ])
    func matchesHandComputedPublishedEquation(input: BMIReferenceWeightInputs, expected: Double) throws {
        let result = try BMIReferenceWeight.evaluate(input)
        #expect(result.unit == .kilogram)
        #expect(abs(result.value.value - expected) < 1e-9)
    }

    @Test func rejectsZeroHeight() {
        let input = BMIReferenceWeightInputs(heightCentimeters: 0)
        #expect(throws: BMIReferenceWeight.ValidationError.invalidHeight) {
            try BMIReferenceWeight.evaluate(input)
        }
    }
}
