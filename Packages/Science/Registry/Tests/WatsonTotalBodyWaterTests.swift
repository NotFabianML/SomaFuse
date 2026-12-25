import Testing
import SomaFuseCore
@testable import SomaFuseScience

@Suite struct WatsonTotalBodyWaterTests {
    @Test(arguments: [
        (WatsonTotalBodyWaterInputs(weightKilograms: 80, heightCentimeters: 180, ageYears: 18, isMale: true), 46.96212),
        (WatsonTotalBodyWaterInputs(weightKilograms: 60, heightCentimeters: 160, ageYears: 45, isMale: false), 29.803)
    ])
    func matchesHandComputedPublishedEquation(input: WatsonTotalBodyWaterInputs, expected: Double) throws {
        let result = try WatsonTotalBodyWater.evaluate(input)
        #expect(result.unit == .kilogram)
        #expect(abs(result.value.value - expected) < 1e-9)
    }

    @Test func rejectsAgeBelow18() {
        let input = WatsonTotalBodyWaterInputs(weightKilograms: 80, heightCentimeters: 180, ageYears: 17.9, isMale: true)
        #expect(throws: WatsonTotalBodyWater.ValidationError.ageOutOfRange) {
            try WatsonTotalBodyWater.evaluate(input)
        }
    }

    @Test func requiresSex() {
        let input = WatsonTotalBodyWaterInputs(weightKilograms: 80, heightCentimeters: 180, ageYears: 18, isMale: nil)
        #expect(throws: WatsonTotalBodyWater.ValidationError.missingInput) {
            try WatsonTotalBodyWater.evaluate(input)
        }
    }
}
