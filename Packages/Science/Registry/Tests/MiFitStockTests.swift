import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private let unknownFrequency = try! CapabilityDescriptor(
    metrics: [],
    acquisitionMode: .known(.liveStream),
    electrodePath: .unknown,
    frequencies: .unknown,
    impedanceComponents: .known([.magnitude])
)

@Suite struct MiFitStockTests {
    @Test func stockEntriesAreLabelledAndCited() throws {
        let entries = EquationRegistry.v1.entries.filter { $0.evidence == .stockCompatible }
        #expect(entries.count == 12)
        for entry in entries {
            #expect(entry.model.identifier.rawValue.hasPrefix("mi-fit-stock-"))
            #expect(entry.model.version.rawValue == "1")
            #expect(entry.population == "Not published (vendor formula)")
            #expect(entry.citations.first?.url.absoluteString == "https://github.com/lolouk44/xiaomi_mi_scale")
            #expect(entry.assumptions == ["Reproduces the formula used by the stock Mi Fit / Zepp app (community reverse-engineered). Not independently validated."])
        }
    }

    @Test func stockEvaluatesWithUnknownPathAndFrequencyWithoutFrequencyAssumption() throws {
        let snapshot = try compositionSnapshot(capabilities: unknownFrequency)
        let evaluation = try EquationRegistry.v1.evaluate(EquationRegistry.miFitStockFatPercentage, sessionID: UUID(uuidString: "00000000-0000-0000-0000-0000000000D4")!, snapshot: snapshot)
        guard case .available = evaluation.outcome else {
            Issue.record("expected an estimate")
            return
        }
        #expect(!evaluation.assumptions.contains { $0.contains("50 kHz") })
    }

    @Test func stockOutcomeRefusesMissingProfileInputs() throws {
        let cases: [(Double?, Double?, Bool?, Restriction, String)] = [
            (nil, 30, false, .invalidHeight, "height-not-set"),
            (175, nil, false, .missingProfile, "age-not-set"),
            (175, 30, nil, .missingProfile, "sex-not-set")
        ]
        for (height, age, isMale, restriction, flag) in cases {
            let outcome = try EquationRegistry.v1.miFitStockOutcome(
                .miFitStockBasalMetabolism, weight: 70, height: height, age: age, isMale: isMale, ohms: nil
            )
            guard case .unavailable(let reason) = outcome else {
                Issue.record("expected a refusal for \(flag)")
                continue
            }
            #expect(reason.restrictions == [restriction])
            #expect(reason.qualityFlags.map(\.rawValue) == [flag])
        }
    }

    @Test func stockRefusesInputsBeyondSourceLimits() throws {
        let limits = [
            try compositionSnapshot(height: 221),
            try compositionSnapshot(weight: 201),
            try compositionSnapshot(weight: 9),
            try compositionSnapshot(birthDate: Date(timeIntervalSince1970: 1_700_000_000 - 100 * 366 * 86_400)),
        ]
        for snapshot in limits {
            guard case .unavailable(let reason) = try compositionOutcome(EquationRegistry.miFitStockBodyScore, snapshot) else {
                Issue.record("expected a refusal")
                continue
            }
            #expect(reason.restrictions == [.unsupportedModel])
            #expect(reason.qualityFlags.map(\.rawValue) == ["input-outside-stock-app-range"])
        }
    }

    @Test func stockRefusesImplausibleImpedance() throws {
        guard case .unavailable(let reason) = try compositionOutcome(EquationRegistry.miFitStockMuscleMass, compositionSnapshot(impedance: 1201)) else {
            Issue.record("expected a refusal")
            return
        }
        #expect(reason.restrictions == [.implausibleImpedance])
    }
}

@Suite struct MiFitStockRangeTests {
    private let formulas = MiFitStockFormulas(MiFitStockInputs(weightKilograms: 70, heightCentimeters: 175, ageYears: 30, isMale: false, impedanceOhms: 500))

    @Test func bodyScoreUsesStockScale() {
        let range = StockRange.bodyScore
        #expect(range.thresholds == [50, 60, 80, 90])
        #expect(range.category(of: 49.9) == .veryBad)
        #expect(range.category(of: 85) == .good)
        #expect(range.category(of: 95) == .better)
    }

    @Test func rangesCoverStockMetricsOnly() {
        #expect(formulas.range(for: .bodyFatPercentage)?.thresholds == [21, 28, 35, 40])
        #expect(formulas.range(for: .bodyWaterPercentage)?.thresholds == [45])
        #expect(formulas.range(for: .metabolicAge) == nil)
        #expect(formulas.range(for: .bodyType) == nil)
    }

    @Test func bodyTypeHasNineClasses() {
        #expect(StockBodyType.allCases.count == 9)
        #expect(StockBodyType(rawValue: Int(formulas.bodyType)) != nil)
    }
}
