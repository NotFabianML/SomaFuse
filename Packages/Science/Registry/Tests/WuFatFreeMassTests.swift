import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private let sessionID = UUID(uuidString: "00000000-0000-0000-0000-0000000000C3")!
private let instant = Date(timeIntervalSince1970: 1_700_000_000)

private func inputs(
    weight: Double? = 60,
    height: Double? = 160,
    age: Double? = 30,
    sex: BiologicalSex? = .female,
    impedance: Double? = 520
) -> WuFatFreeMassInputs {
    WuFatFreeMassInputs(weightKilograms: weight, heightCentimeters: height, ageYears: age, sex: sex, impedanceOhms: impedance)
}

private func kilograms(_ outcome: EstimateOutcome) -> Double? {
    guard case .available(let quantity) = outcome, quantity.unit == .kilogram else { return nil }
    return quantity.value.value
}

private func reason(_ outcome: EstimateOutcome) -> UnavailableReason? {
    guard case .unavailable(let reason) = outcome else { return nil }
    return reason
}

private func descriptor(hertz: [Double]?) throws -> CapabilityDescriptor {
    try CapabilityDescriptor(
        metrics: [],
        acquisitionMode: .known(.liveStream),
        electrodePath: .known(.footToFoot),
        frequencies: hertz.map { .known(try Frequencies($0)) } ?? .unknown,
        impedanceComponents: .known([.magnitude])
    )
}

private func magnitude() throws -> Observation {
    try Observation(
        id: UUID(),
        sessionID: sessionID,
        metric: .impedanceMagnitude,
        origin: .measured,
        input: .scalar(Scalar(520)),
        inputUnit: .ohm,
        source: Source(provider: Identifier("synthetic"), key: Identifier("local-1"), acquiredAt: instant, sampleID: nil)
    )
}

@Suite struct WuFatFreeMassTests {
    @Test(arguments: [
        (inputs(), 40.61192308),
        (inputs(weight: 80, height: 178, age: 45, sex: .male, impedance: 480), 57.38728333),
        (inputs(weight: 50, height: 150, age: 60, impedance: 600), 29.87),
        (inputs(weight: 60, height: 170, age: 16, sex: .male, impedance: 500), 54.0172)
    ])
    func matchesHandComputedPublishedEquation(input: WuFatFreeMassInputs, expected: Double) throws {
        let value = try #require(kilograms(WuFatFreeMass.evaluate(input)))
        #expect(abs(value - expected) < 1e-7)
    }

    @Test func acceptsUpperAgeBoundaryAndRefusesOutsidePublishedRanges() throws {
        #expect(kilograms(try WuFatFreeMass.evaluate(inputs(age: 75))) != nil)
        let young = try #require(reason(WuFatFreeMass.evaluate(inputs(age: 15.9))))
        #expect(young.restrictions == [.unsupportedModel])
        #expect(young.qualityFlags.map(\.rawValue) == ["age-outside-published-range"])
        let thin = try #require(reason(WuFatFreeMass.evaluate(inputs(weight: 40))))
        #expect(thin.restrictions == [.unsupportedModel])
        #expect(thin.qualityFlags.map(\.rawValue) == ["body-mass-index-outside-published-range"])
    }

    @Test func reportsMissingAndInvalidInputs() throws {
        let noSex = try #require(reason(WuFatFreeMass.evaluate(inputs(sex: nil))))
        #expect(noSex.restrictions == [.missingProfile])
        let noAge = try #require(reason(WuFatFreeMass.evaluate(inputs(age: nil))))
        #expect(noAge.restrictions == [.missingProfile])
        let noImpedance = try #require(reason(WuFatFreeMass.evaluate(inputs(impedance: nil))))
        #expect(noImpedance.restrictions == [.missingMeasurement])
        let badHeight = try #require(reason(WuFatFreeMass.evaluate(inputs(height: 0))))
        #expect(badHeight.restrictions == [.invalidHeight])
    }

    @Test func entryIsUnverifiedFatFreeMassNeverMuscle() throws {
        let entry = try #require(EquationRegistry.v1.entry(for: EquationRegistry.wu))
        #expect(entry.evidence == .unverified)
        #expect(entry.metric == .fatFreeMass)
        #expect(entry.requirement == SignalRequirement(electrodePath: .footToFoot, frequencyHertz: 50_000, minimumFrequencyCount: 1, components: [.magnitude]))
        #expect(entry.citations.map(\.url.absoluteString) == ["https://doi.org/10.1186/s12937-015-0041-0"])
        #expect(OutputCatalog.v1.status(for: .muscleMass, registry: EquationRegistry.v1) == .unavailable([.vendorDefinitionOnly, .noCompatibleEquation, .requiresIndependentValidation]))
    }

    @Test func unknownFrequencyIsRefusedWithFrequencyReason() throws {
        let snapshot = try InputSnapshot(profile: nil, observations: [magnitude()], capabilities: descriptor(hertz: nil))
        let evaluation = try EquationRegistry.v1.evaluate(EquationRegistry.wu, sessionID: sessionID, snapshot: snapshot)
        let refusal = try #require(reason(evaluation.outcome))
        #expect(refusal.restrictions == [.incompatibleFrequency, .unsupportedModel])
        #expect(refusal.qualityFlags.map(\.rawValue) == ["frequencies-unknown"])
    }

    @Test func matchingDescriptorStillWaitsForVerifiedEvidence() throws {
        let snapshot = try InputSnapshot(profile: nil, observations: [magnitude()], capabilities: descriptor(hertz: [50_000]))
        let evaluation = try EquationRegistry.v1.evaluate(EquationRegistry.wu, sessionID: sessionID, snapshot: snapshot)
        let refusal = try #require(reason(evaluation.outcome))
        #expect(refusal.restrictions == [.unsupportedModel])
        #expect(refusal.qualityFlags.isEmpty)
    }
}
