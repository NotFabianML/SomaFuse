import Foundation
import Testing
import SomaFuseCore
import SomaFuseScience

private struct DerivedCompositionCase: Decodable {
    let id: String
    let weightKg: Double
    let heightCm: Double
    let ageYears: Int
    let sex: String
    let impedanceOhm: Double?
    let expectedFatMassKg: Double?
    let expectedFatPercent: Double?
    let fatUnavailableReason: String?
    let expectedWaterPercent: Double
    let expectedFfmi: Double?
    let expectedFmi: Double?
    let expectedCunninghamKcal: Double?
}

private struct DerivedCompositionFixture: Decodable {
    let cases: [DerivedCompositionCase]
}

@Suite struct DerivedCompositionFixtureParityTests {
    @Test func registryMatchesSharedPythonFixture() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let fixture = try decoder.decode(
            DerivedCompositionFixture.self, from: sharedFixtureData("derived_composition_cases.json")
        )
        #expect(!fixture.cases.isEmpty)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let sexes: [String: BiologicalSex] = ["F": .female, "M": .male]
        let refusals: [String: (Restriction, [String])] = [
            "estimate-below-zero": (.unsupportedModel, ["estimate-below-zero"]),
            "missing_input": (.missingMeasurement, []),
        ]

        for fixtureCase in fixture.cases {
            let birthDate = try #require(calendar.date(byAdding: .year, value: -fixtureCase.ageYears, to: compositionInstant))
            let sex = try #require(sexes[fixtureCase.sex])
            let snapshot = try compositionSnapshot(
                impedance: fixtureCase.impedanceOhm,
                birthDate: birthDate,
                sex: sex,
                weight: fixtureCase.weightKg,
                height: fixtureCase.heightCm
            )
            let outputs: [(ModelIdentity, Double?, MeasurementUnit)] = [
                (EquationRegistry.wuFatMass, fixtureCase.expectedFatMassKg, .kilogram),
                (EquationRegistry.wuFatPercentage, fixtureCase.expectedFatPercent, .percent),
                (EquationRegistry.watsonPercentage, fixtureCase.expectedWaterPercent, .percent),
                (EquationRegistry.wuFatFreeMassIndex, fixtureCase.expectedFfmi, .kilogramPerSquareMeter),
                (EquationRegistry.wuFatMassIndex, fixtureCase.expectedFmi, .kilogramPerSquareMeter),
                (EquationRegistry.cunningham, fixtureCase.expectedCunninghamKcal, .kilocaloriePerDay),
            ]
            for (model, expected, unit) in outputs {
                let context = "\(fixtureCase.id) / \(model.identifier.rawValue)"
                switch (try compositionOutcome(model, snapshot), expected) {
                case (.available(let quantity), let expected?):
                    #expect(quantity.unit == unit, "\(context)")
                    #expect(abs(quantity.value.value - expected) <= 1e-9, "\(context)")
                case (.unavailable(let reason), nil):
                    let key = try #require(fixtureCase.fatUnavailableReason, "\(context)")
                    let (restriction, flags) = try #require(refusals[key], "\(context)")
                    #expect(reason.restrictions == [restriction], "\(context)")
                    #expect(reason.qualityFlags.map(\.rawValue) == flags, "\(context)")
                default:
                    Issue.record("Outcome mismatch for \(context)")
                }
            }
        }
    }
}
