import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private struct BodyMassIndexCase: Decodable {
    let id: String
    let weightKg: Double?
    let heightCm: Double?
    let expectedBmi: Double?
    let unavailableReason: String?

    enum CodingKeys: String, CodingKey {
        case id
        case weightKg = "weight_kg"
        case heightCm = "height_cm"
        case expectedBmi = "expected_bmi"
        case unavailableReason = "unavailable_reason"
    }
}

private struct BodyMassIndexFixture: Decodable {
    let cases: [BodyMassIndexCase]
}

private let fixtureURL = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("Research/validation/fixtures/bmi_cases.json")

private let sessionID = UUID(uuidString: "00000000-0000-0000-0000-0000000000C3")!
private let instant = Date(timeIntervalSince1970: 1_700_000_000)

private let expectedRestrictions: [String: Set<Restriction>] = [
    "missing_weight": [.missingMeasurement],
    "invalid_weight": [.missingMeasurement],
    "missing_height": [.invalidHeight],
]

@Suite struct BodyMassIndexFixtureParityTests {
    @Test func swiftMatchesSharedPythonFixture() throws {
        let fixture = try JSONDecoder().decode(BodyMassIndexFixture.self, from: Data(contentsOf: fixtureURL))
        #expect(!fixture.cases.isEmpty)
        for fixtureCase in fixture.cases {
            let observations = try fixtureCase.weightKg.map { weight in
                [try Observation(
                    id: UUID(),
                    sessionID: sessionID,
                    metric: .weight,
                    origin: .measured,
                    input: .scalar(Scalar(weight)),
                    inputUnit: .kilogram,
                    source: Source(provider: Identifier("synthetic"), key: Identifier("local-1"), acquiredAt: instant, sampleID: nil)
                )]
            } ?? []
            let profile = try Profile(
                revision: ProfileRevisionID(),
                createdAt: instant,
                inputs: ProfileInputs(heightCentimeters: fixtureCase.heightCm)
            )
            let evaluation = try EquationRegistry.v1.evaluate(
                EquationRegistry.bodyMassIndex,
                sessionID: sessionID,
                snapshot: InputSnapshot(profile: profile, observations: observations, capabilities: nil)
            )
            switch (evaluation.outcome, fixtureCase.expectedBmi) {
            case (.available(let quantity), let expected?):
                #expect(abs(quantity.value.value - expected) <= 1e-9, "\(fixtureCase.id)")
            case (.unavailable(let reason), nil):
                let key = try #require(fixtureCase.unavailableReason, "\(fixtureCase.id)")
                #expect(reason.restrictions == expectedRestrictions[key], "\(fixtureCase.id)")
            default:
                Issue.record("outcome mismatch for \(fixtureCase.id)")
            }
        }
    }
}
