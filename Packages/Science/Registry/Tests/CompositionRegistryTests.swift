import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private let sessionID = UUID(uuidString: "00000000-0000-0000-0000-0000000000D4")!
private let instant = Date(timeIntervalSince1970: 1_700_000_000)
private let birth = Date(timeIntervalSince1970: 1_700_000_000 - 30 * 366 * 86_400)

private func observation(_ metric: Metric, _ value: Double, _ unit: MeasurementUnit) throws -> Observation {
    try Observation(
        id: UUID(),
        sessionID: sessionID,
        metric: metric,
        origin: .measured,
        input: .scalar(Scalar(value)),
        inputUnit: unit,
        source: Source(provider: Identifier("synthetic"), key: Identifier("local-1"), acquiredAt: instant, sampleID: nil)
    )
}

private let footToFoot = try! CapabilityDescriptor(
    metrics: [],
    acquisitionMode: .known(.liveStream),
    electrodePath: .known(.footToFoot),
    frequencies: .known(Frequencies([50_000])),
    impedanceComponents: .known([.magnitude])
)

private func snapshot(
    impedance: Double? = 520,
    birthDate: Date? = birth,
    sex: BiologicalSex? = .female,
    weight: Double = 60,
    capabilities: CapabilityDescriptor = footToFoot
) throws -> InputSnapshot {
    var observations = [try observation(.weight, weight, .kilogram)]
    if let impedance { observations.append(try observation(.impedanceMagnitude, impedance, .ohm)) }
    let profile = try Profile(
        revision: ProfileRevisionID(),
        createdAt: instant,
        inputs: ProfileInputs(heightCentimeters: 160, birthDate: birthDate, sex: sex, now: instant)
    )
    return InputSnapshot(profile: profile, observations: observations, capabilities: capabilities)
}

private func outcome(_ model: ModelIdentity, _ input: InputSnapshot) throws -> EstimateOutcome {
    try EquationRegistry.v1.evaluate(model, sessionID: sessionID, snapshot: input).outcome
}

private func value(_ outcome: EstimateOutcome) -> Double? {
    guard case .available(let quantity) = outcome else { return nil }
    return quantity.value.value
}

private func reason(_ outcome: EstimateOutcome) -> UnavailableReason? {
    guard case .unavailable(let reason) = outcome else { return nil }
    return reason
}

private let impedanceModels = [EquationRegistry.wu, EquationRegistry.matias, EquationRegistry.wuFatMass, EquationRegistry.wuFatPercentage, EquationRegistry.janssen]
private let profileModels = impedanceModels + [EquationRegistry.watson, EquationRegistry.watsonPercentage, EquationRegistry.mifflin]

@Suite struct CompositionRegistryTests {
    @Test func wuEvaluatesWithUnknownFrequency() throws {
        let capabilities = try CapabilityDescriptor(
            metrics: [],
            acquisitionMode: .known(.liveStream),
            electrodePath: .known(.footToFoot),
            frequencies: .unknown,
            impedanceComponents: .known([.magnitude])
        )
        let evaluation = try EquationRegistry.v1.evaluate(
            EquationRegistry.wu, sessionID: sessionID, snapshot: snapshot(capabilities: capabilities)
        )
        #expect(value(evaluation.outcome) != nil)
        #expect(evaluation.qualityFlags.map(\.rawValue) == ["frequencies-unknown"])
        #expect(evaluation.assumptions.contains("Frequency assumed to be 50 kHz from community firmware analysis; not confirmed for this scale."))
    }

    @Test func everyEntryEvaluatesFromCompleteInputs() throws {
        let input = try snapshot()
        let all = impedanceModels + [EquationRegistry.watson, EquationRegistry.watsonPercentage, EquationRegistry.mifflin, EquationRegistry.referenceWeight]
        for model in all {
            #expect(value(try outcome(model, input)) != nil, "\(model.identifier.rawValue)")
        }
    }

    @Test func derivedEntriesFollowWuFatFreeMass() throws {
        let input = try snapshot()
        let fatFree = try #require(value(outcome(EquationRegistry.wu, input)))
        #expect(try #require(value(outcome(EquationRegistry.wuFatMass, input))) == 60 - fatFree)
        #expect(abs(try #require(value(outcome(EquationRegistry.wuFatPercentage, input))) - (60 - fatFree) / 60 * 100) < 1e-9)
        #expect(EquationRegistry.v1.entry(for: EquationRegistry.wuFatMass)?.source == EquationRegistry.wu)
    }

    @Test func janssenRecordsItsResistanceAssumption() throws {
        let entry = try #require(EquationRegistry.v1.entry(for: EquationRegistry.janssen))
        #expect(entry.assumptions.contains("impedance magnitude used as resistance"))
    }

    @Test func missingProfileInputsAreRefused() throws {
        for model in profileModels {
            let noSex = try #require(reason(outcome(model, snapshot(sex: nil))))
            #expect(noSex.restrictions == [.missingProfile])
            #expect(noSex.qualityFlags.map(\.rawValue) == ["sex-not-set"])
            let noAge = try #require(reason(outcome(model, snapshot(birthDate: nil))))
            #expect(noAge.restrictions == [.missingProfile])
        }
    }

    @Test func missingOrImplausibleImpedanceIsRefused() throws {
        for model in impedanceModels {
            #expect(try #require(reason(outcome(model, snapshot(impedance: nil)))).restrictions == [.missingMeasurement])
            for ohms in [199.0, 1201.0] {
                let refused = try #require(reason(outcome(model, snapshot(impedance: ohms))))
                #expect(refused.restrictions == [.implausibleImpedance])
                #expect(refused.qualityFlags.map(\.rawValue) == ["impedance-outside-plausible-range"])
            }
        }
        #expect(value(try outcome(EquationRegistry.watson, snapshot(impedance: nil))) != nil)
    }

    @Test func ageOutsideEquationRangeIsRefused() throws {
        let child = Date(timeIntervalSince1970: 1_700_000_000 - 10 * 366 * 86_400)
        for model in profileModels {
            let refused = try #require(reason(outcome(model, snapshot(birthDate: child))))
            #expect(refused.restrictions == [.unsupportedModel])
            #expect(refused.qualityFlags.map(\.rawValue) == ["age-outside-published-range"])
        }
    }

    @Test func fatMassBelowZeroHasItsOwnFlag() throws {
        let input = try snapshot(impedance: 200, weight: 41)
        let refused = try #require(reason(outcome(EquationRegistry.wuFatMass, input)))
        #expect(refused.restrictions == [.unsupportedModel])
        #expect(refused.qualityFlags.map(\.rawValue) == ["estimate-below-zero"])
    }

    @Test func matiasComparesWithWuAndKeepsItsAgeRange() throws {
        let entry = try #require(EquationRegistry.v1.entry(for: EquationRegistry.matias))
        #expect(entry.evidence == .unverified)
        #expect(entry.assumptions.contains("impedance magnitude used as resistance"))
        let expected = -2.261 + 0.327 * 160 * 160 / 520 + 0.525 * 60
        #expect(abs(try #require(value(outcome(EquationRegistry.matias, snapshot()))) - expected) < 1e-9)
        let older = Date(timeIntervalSince1970: 1_700_000_000 - 45 * 366 * 86_400)
        let refused = try #require(reason(outcome(EquationRegistry.matias, snapshot(birthDate: older))))
        #expect(refused.qualityFlags.map(\.rawValue) == ["age-outside-published-range"])
    }
}
