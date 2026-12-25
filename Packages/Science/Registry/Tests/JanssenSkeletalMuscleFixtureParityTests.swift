import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private struct JanssenCase: Decodable {
    let id: String
    let heightCm: Double?
    let ageYears: Double?
    let sex: String?
    let resistanceOhm: Double?
    let expectedKg: Double?
    let unavailableReason: String?

    enum CodingKeys: String, CodingKey {
        case id, sex
        case heightCm = "height_cm"
        case ageYears = "age_years"
        case resistanceOhm = "resistance_ohm"
        case expectedKg = "expected_kg"
        case unavailableReason = "unavailable_reason"
    }
}

private struct JanssenFixture: Decodable {
    let cases: [JanssenCase]
}

private let sexes = ["F": false, "M": true]

private let expectedErrors: [String: JanssenSkeletalMuscle.ValidationError] = [
    "age_out_of_range": .ageOutOfRange,
    "missing_input": .missingInput,
]

@Suite struct JanssenSkeletalMuscleFixtureParityTests {
    @Test func swiftMatchesSharedPythonFixture() throws {
        let fixture = try JSONDecoder().decode(JanssenFixture.self, from: sharedFixtureData("janssen_cases.json"))
        #expect(!fixture.cases.isEmpty)
        for fixtureCase in fixture.cases {
            let inputs = JanssenSkeletalMuscleInputs(
                heightCentimeters: fixtureCase.heightCm,
                ageYears: fixtureCase.ageYears,
                isMale: fixtureCase.sex.flatMap { sexes[$0] },
                resistanceOhms: fixtureCase.resistanceOhm
            )
            if let expected = fixtureCase.expectedKg {
                let quantity = try JanssenSkeletalMuscle.evaluate(inputs)
                #expect(quantity.unit == .kilogram, "\(fixtureCase.id)")
                #expect(abs(quantity.value.value - expected) <= 1e-9, "\(fixtureCase.id)")
            } else {
                let reason = try #require(fixtureCase.unavailableReason, "\(fixtureCase.id)")
                let error = try #require(expectedErrors[reason], "\(fixtureCase.id)")
                #expect(throws: error, "\(fixtureCase.id)") {
                    try JanssenSkeletalMuscle.evaluate(inputs)
                }
            }
        }
    }
}
