import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private struct BMIReferenceWeightCase: Decodable {
    let id: String
    let heightCm: Double?
    let expectedKg: Double?
    let unavailableReason: String?

    enum CodingKeys: String, CodingKey {
        case id
        case heightCm = "height_cm"
        case expectedKg = "expected_kg"
        case unavailableReason = "unavailable_reason"
    }
}

private struct BMIReferenceWeightFixture: Decodable {
    let cases: [BMIReferenceWeightCase]
}

private let referenceWeightExpectedErrors: [String: BMIReferenceWeight.ValidationError] = [
    "missing_input": .missingInput,
]

@Suite struct BMIReferenceWeightFixtureParityTests {
    @Test func swiftMatchesSharedPythonFixture() throws {
        let fixture = try JSONDecoder().decode(BMIReferenceWeightFixture.self, from: sharedFixtureData("bmi_reference_weight_cases.json"))
        #expect(!fixture.cases.isEmpty)
        for fixtureCase in fixture.cases {
            let inputs = BMIReferenceWeightInputs(
                heightCentimeters: fixtureCase.heightCm
            )
            if let expected = fixtureCase.expectedKg {
                let quantity = try BMIReferenceWeight.evaluate(inputs)
                #expect(quantity.unit == .kilogram, "\(fixtureCase.id)")
                #expect(abs(quantity.value.value - expected) <= 1e-9, "\(fixtureCase.id)")
            } else {
                let reason = try #require(fixtureCase.unavailableReason, "\(fixtureCase.id)")
                let error = try #require(referenceWeightExpectedErrors[reason], "\(fixtureCase.id)")
                #expect(throws: error, "\(fixtureCase.id)") {
                    try BMIReferenceWeight.evaluate(inputs)
                }
            }
        }
    }
}
