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
