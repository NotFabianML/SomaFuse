import Testing
import SomaFuseCore
@testable import SomaFuseScience

@Suite struct JanssenSkeletalMuscleTests {
    @Test(arguments: [
        (JanssenSkeletalMuscleInputs(heightCentimeters: 180, ageYears: 18, isMale: true, resistanceOhms: 540), 31.709),
        (JanssenSkeletalMuscleInputs(heightCentimeters: 160, ageYears: 86, isMale: false, resistanceOhms: 512), 19.046)
    ])
    func matchesHandComputedPublishedEquation(input: JanssenSkeletalMuscleInputs, expected: Double) throws {
        let result = try JanssenSkeletalMuscle.evaluate(input)
        #expect(result.unit == .kilogram)
        #expect(abs(result.value.value - expected) < 1e-9)
    }

    @Test func rejectsAgeAbove86() {
        let input = JanssenSkeletalMuscleInputs(heightCentimeters: 160, ageYears: 86.1, isMale: false, resistanceOhms: 512)
        #expect(throws: JanssenSkeletalMuscle.ValidationError.ageOutOfRange) {
            try JanssenSkeletalMuscle.evaluate(input)
        }
    }

    @Test func requiresResistance() {
        let input = JanssenSkeletalMuscleInputs(heightCentimeters: 160, ageYears: 86, isMale: false, resistanceOhms: nil)
        #expect(throws: JanssenSkeletalMuscle.ValidationError.missingInput) {
            try JanssenSkeletalMuscle.evaluate(input)
        }
    }
}
