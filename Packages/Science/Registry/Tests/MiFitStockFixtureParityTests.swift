import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private struct StockCase: Decodable {
    let id: String
    let weightKg: Double
    let heightCm: Double
    let ageYears: Int
    let sex: String
    let impedanceOhm: Double
    let expected: [String: Double]

    enum CodingKeys: String, CodingKey {
        case id, sex, expected
        case weightKg = "weight_kg"
        case heightCm = "height_cm"
        case ageYears = "age_years"
        case impedanceOhm = "impedance_ohm"
    }
}

private struct StockFixture: Decodable {
    let cases: [StockCase]
}

private let stockOutputs: [(ModelIdentity, String, MeasurementUnit)] = [
    (EquationRegistry.miFitStockFatPercentage, "fat_percentage", .percent),
    (EquationRegistry.miFitStockWaterPercentage, "water_percentage", .percent),
    (EquationRegistry.miFitStockBoneMass, "bone_mass_kg", .kilogram),
    (EquationRegistry.miFitStockMuscleMass, "muscle_mass_kg", .kilogram),
    (EquationRegistry.miFitStockProteinPercentage, "protein_percentage", .percent),
    (EquationRegistry.miFitStockVisceralFat, "visceral_fat", .level),
    (EquationRegistry.miFitStockBasalMetabolism, "basal_metabolism_kcal", .kilocaloriePerDay),
    (EquationRegistry.miFitStockMetabolicAge, "metabolic_age_years", .year),
    (EquationRegistry.miFitStockIdealWeight, "ideal_weight_kg", .kilogram),
    (EquationRegistry.miFitStockLeanBodyMass, "lean_body_mass_kg", .kilogram),
    (EquationRegistry.miFitStockBodyType, "body_type", .level),
    (EquationRegistry.miFitStockBodyScore, "body_score", .point),
]

@Suite struct MiFitStockFixtureParityTests {
    @Test func registryMatchesStockAppFixture() throws {
        let fixture = try JSONDecoder().decode(StockFixture.self, from: sharedFixtureData("mi_fit_stock_cases.json"))
        #expect(!fixture.cases.isEmpty)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt

        for stockCase in fixture.cases {
            let birthDate = try #require(calendar.date(byAdding: .year, value: -stockCase.ageYears, to: compositionInstant))
            let snapshot = try compositionSnapshot(
                impedance: stockCase.impedanceOhm,
                birthDate: birthDate,
                sex: stockCase.sex == "M" ? .male : .female,
                weight: stockCase.weightKg,
                height: stockCase.heightCm
            )
            for (model, key, unit) in stockOutputs {
                let context = "\(stockCase.id) / \(key)"
                let expected = try #require(stockCase.expected[key], "\(context)")
                guard case .available(let quantity) = try compositionOutcome(model, snapshot) else {
                    Issue.record("Unavailable for \(context)")
                    continue
                }
                #expect(quantity.unit == unit, "\(context)")
                #expect(abs(quantity.value.value - expected) <= 1e-9, "\(context)")
            }
        }
    }
}
