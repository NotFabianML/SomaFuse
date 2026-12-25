import Foundation
import Testing
@testable import SomaFuseScience

private struct MifflinCase: Decodable {
    let id: String
    let weightKg: Double?
    let heightCm: Double?
    let ageYears: Double?
    let sex: String?
    let expectedKilocaloriesPerDay: Double?
    let unavailableReason: String?

    enum CodingKeys: String, CodingKey {
        case id, sex
        case weightKg = "weight_kg"
        case heightCm = "height_cm"
        case ageYears = "age_years"
        case expectedKilocaloriesPerDay = "expected_kcal_per_day"
        case unavailableReason = "unavailable_reason"
    }
}

private struct MifflinFixture: Decodable {
    let cases: [MifflinCase]
}

private let mifflinSexes = ["F": false, "M": true]

private let mifflinExpectedErrors: [String: MifflinStJeorRestingEnergy.ValidationError] = [
    "age_out_of_range": .ageOutOfRange,
    "missing_input": .missingInput,
]

@Suite struct MifflinStJeorRestingEnergyFixtureParityTests {
    @Test func swiftMatchesSharedPythonFixture() throws {
        let fixture = try JSONDecoder().decode(MifflinFixture.self, from: sharedFixtureData("mifflin_cases.json"))
        #expect(!fixture.cases.isEmpty)
        for fixtureCase in fixture.cases {
            let inputs = MifflinStJeorRestingEnergyInputs(
                weightKilograms: fixtureCase.weightKg,
                heightCentimeters: fixtureCase.heightCm,
                ageYears: fixtureCase.ageYears,
                isMale: fixtureCase.sex.flatMap { mifflinSexes[$0] }
            )
            if let expected = fixtureCase.expectedKilocaloriesPerDay {
                let result = try MifflinStJeorRestingEnergy.evaluate(inputs)
                #expect(abs(result.kilocaloriesPerDay - expected) <= 1e-9, "\(fixtureCase.id)")
            } else {
                let reason = try #require(fixtureCase.unavailableReason, "\(fixtureCase.id)")
                let error = try #require(mifflinExpectedErrors[reason], "\(fixtureCase.id)")
                #expect(throws: error, "\(fixtureCase.id)") {
                    try MifflinStJeorRestingEnergy.evaluate(inputs)
                }
            }
        }
    }
}
