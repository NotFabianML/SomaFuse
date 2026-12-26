import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private struct WatsonCase: Decodable {
    let id: String
    let weightKg: Double?
    let heightCm: Double?
    let ageYears: Double?
    let sex: String?
    let expectedKg: Double?
    let unavailableReason: String?

    enum CodingKeys: String, CodingKey {
        case id, sex
        case weightKg = "weight_kg"
        case heightCm = "height_cm"
        case ageYears = "age_years"
        case expectedKg = "expected_kg"
        case unavailableReason = "unavailable_reason"
    }
}

private struct WatsonFixture: Decodable {
    let cases: [WatsonCase]
}

private let sexes = ["F": false, "M": true]

private let expectedErrors: [String: WatsonTotalBodyWater.ValidationError] = [
    "age_out_of_range": .ageOutOfRange,
    "missing_input": .missingInput,
]

@Suite struct WatsonTotalBodyWaterFixtureParityTests {
    @Test func swiftMatchesSharedPythonFixture() throws {
        let fixture = try JSONDecoder().decode(WatsonFixture.self, from: sharedFixtureData("watson_cases.json"))
        #expect(!fixture.cases.isEmpty)
        for fixtureCase in fixture.cases {
            let inputs = WatsonTotalBodyWaterInputs(
                weightKilograms: fixtureCase.weightKg,
                heightCentimeters: fixtureCase.heightCm,
                ageYears: fixtureCase.ageYears,
                isMale: fixtureCase.sex.flatMap { sexes[$0] }
            )
            if let expected = fixtureCase.expectedKg {
                let quantity = try WatsonTotalBodyWater.evaluate(inputs)
                #expect(quantity.unit == .kilogram, "\(fixtureCase.id)")
                #expect(abs(quantity.value.value - expected) <= 1e-9, "\(fixtureCase.id)")
            } else {
                let reason = try #require(fixtureCase.unavailableReason, "\(fixtureCase.id)")
                let error = try #require(expectedErrors[reason], "\(fixtureCase.id)")
                #expect(throws: error, "\(fixtureCase.id)") {
                    try WatsonTotalBodyWater.evaluate(inputs)
                }
            }
        }
    }
}
