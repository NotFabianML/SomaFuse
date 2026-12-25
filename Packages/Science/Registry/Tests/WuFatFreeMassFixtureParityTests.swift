import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private struct WuCase: Decodable {
    let id: String
    let weightKg: Double?
    let heightCm: Double?
    let ageYears: Double?
    let sex: String?
    let impedanceOhm: Double?
    let expectedKg: Double?
    let unavailableReason: String?

    enum CodingKeys: String, CodingKey {
        case id, sex
        case weightKg = "weight_kg"
        case heightCm = "height_cm"
        case ageYears = "age_years"
        case impedanceOhm = "impedance_ohm"
        case expectedKg = "expected_kg"
        case unavailableReason = "unavailable_reason"
    }
}

private struct WuFixture: Decodable {
    let cases: [WuCase]
}

private let sexes: [String: BiologicalSex] = ["F": .female, "M": .male]

private let expectedRestrictions: [String: Set<Restriction>] = [
    "age_out_of_range": [.unsupportedModel],
    "bmi_out_of_range": [.unsupportedModel],
    "missing_sex": [.missingProfile],
    "missing_impedance": [.missingMeasurement],
]

private let expectedFlags: [String: Set<String>] = [
    "age_out_of_range": ["age-outside-published-range"],
    "bmi_out_of_range": ["body-mass-index-outside-published-range"],
    "missing_sex": ["sex-not-set"],
]

@Suite struct WuFatFreeMassFixtureParityTests {
    @Test func swiftMatchesSharedPythonFixture() throws {
        let fixture = try JSONDecoder().decode(WuFixture.self, from: sharedFixtureData("wu_cases.json"))
        #expect(!fixture.cases.isEmpty)
        for fixtureCase in fixture.cases {
            let outcome = try WuFatFreeMass.evaluate(WuFatFreeMassInputs(
                weightKilograms: fixtureCase.weightKg,
                heightCentimeters: fixtureCase.heightCm,
                ageYears: fixtureCase.ageYears,
                sex: fixtureCase.sex.flatMap { sexes[$0] },
                impedanceOhms: fixtureCase.impedanceOhm
            ))
            switch (outcome, fixtureCase.expectedKg) {
            case (.available(let quantity), let expected?):
                #expect(quantity.unit == .kilogram, "\(fixtureCase.id)")
                #expect(abs(quantity.value.value - expected) <= 1e-9, "\(fixtureCase.id)")
            case (.unavailable(let reason), nil):
                let reasonKey = try #require(fixtureCase.unavailableReason, "\(fixtureCase.id)")
                let key = reasonKey == "missing_input" ? (fixtureCase.sex == nil ? "missing_sex" : "missing_impedance") : reasonKey
                #expect(reason.restrictions == expectedRestrictions[key], "\(fixtureCase.id)")
                #expect(Set(reason.qualityFlags.map(\.rawValue)) == expectedFlags[key, default: []], "\(fixtureCase.id)")
            default:
                Issue.record("outcome mismatch for \(fixtureCase.id)")
            }
        }
    }
}
