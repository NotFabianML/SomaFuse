import Foundation
import Testing
import SomaFuseCore
@testable import SomaFuseScience

private let sessionID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
private let otherSessionID = UUID(uuidString: "00000000-0000-0000-0000-0000000000B2")!
private let instant = Date(timeIntervalSince1970: 1_700_000_000)

private func observation(
    _ metric: Metric,
    _ value: Double,
    unit: MeasurementUnit,
    session: UUID = sessionID
) throws -> Observation {
    try Observation(
        id: UUID(),
        sessionID: session,
        metric: metric,
        origin: .measured,
        input: .scalar(Scalar(value)),
        inputUnit: unit,
        source: Source(provider: Identifier("synthetic"), key: Identifier("local-1"), acquiredAt: instant, sampleID: nil)
    )
}

private func profile(height: Double?) throws -> Profile {
    try Profile(revision: ProfileRevisionID(), createdAt: instant, inputs: ProfileInputs(heightCentimeters: height))
}

private func capabilities(
    path: Known<ElectrodePath>,
    hertz: [Double]?,
    components: Set<ImpedanceComponent>?
) throws -> CapabilityDescriptor {
    try CapabilityDescriptor(
        metrics: [],
        acquisitionMode: .known(.liveStream),
        electrodePath: path,
        frequencies: hertz.map { .known(try Frequencies($0)) } ?? .unknown,
        impedanceComponents: components.map { .known($0) } ?? .unknown
    )
}

private func snapshot(
    _ observations: [Observation],
    height: Double? = 175,
    caps: CapabilityDescriptor? = nil,
    withProfile: Bool = true
) throws -> InputSnapshot {
    InputSnapshot(profile: withProfile ? try profile(height: height) : nil, observations: observations, capabilities: caps)
}

private func restrictions(_ evaluation: EquationEvaluation) -> Set<Restriction> {
    if case .unavailable(let reason) = evaluation.outcome { return reason.restrictions }
    return []
}

private func flags(_ evaluation: EquationEvaluation) throws -> Set<Identifier> {
    if case .unavailable(let reason) = evaluation.outcome { return reason.qualityFlags }
    return []
}

@Suite struct BodyMassIndexTests {
    @Test func computesFromKilogramsAndCentimetersAndPreservesRawInput() throws {
        let weight = try observation(.weight, 154.32, unit: .pound)
        let input = try snapshot([weight])
        let evaluation = try EquationRegistry.v1.evaluate(EquationRegistry.bodyMassIndex, sessionID: sessionID, snapshot: input)
        let kilograms = 154.32 * 0.45359237
        let expected = kilograms / (1.75 * 1.75)
        guard case .available(let quantity) = evaluation.outcome else { Issue.record("unavailable"); return }
        #expect(quantity.unit == .kilogramPerSquareMeter)
        #expect(quantity.value.value == expected)
        let resolved = try #require(evaluation.bodyMassIndexInputs)
        #expect(resolved.rawWeight == .scalar(try Scalar(154.32)))
        #expect(resolved.rawWeightUnit == .pound)
        #expect(resolved.weightKilograms.value == kilograms)
        #expect(resolved.heightCentimeters.value == 175)
        #expect(resolved.weightObservationID == weight.id)
        #expect(resolved.profileRevision == input.profile?.revision)
        let estimate = try #require(evaluation.estimate)
        #expect(estimate.model == EquationRegistry.bodyMassIndex)
        #expect(estimate.metric == .bodyMassIndex)
        #expect(estimate.inputs.observationIDs == [weight.id])
        try estimate.inputs.verify(against: input)
        #expect(evaluation.citations.contains { $0.url.absoluteString == "https://www.cdc.gov/bmi/about/index.html" })
    }

    @Test func isDeterministic() throws {
        let input = try snapshot([observation(.weight, 70, unit: .kilogram)])
        let first = try EquationRegistry.v1.evaluate(EquationRegistry.bodyMassIndex, sessionID: sessionID, snapshot: input)
        let second = try EquationRegistry.v1.evaluate(EquationRegistry.bodyMassIndex, sessionID: sessionID, snapshot: input)
        #expect(first == second)
    }

    @Test func missingProfileAndHeightAreExplicit() throws {
        let weight = try observation(.weight, 70, unit: .kilogram)
        let noProfile = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex, sessionID: sessionID, snapshot: snapshot([weight], withProfile: false)
        )
        #expect(restrictions(noProfile) == [.missingProfile])
        #expect(noProfile.estimate != nil)
        let noHeight = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex, sessionID: sessionID, snapshot: snapshot([weight], height: nil)
        )
        #expect(restrictions(noHeight) == [.invalidHeight])
    }

    @Test func missingWeightHasNoLineage() throws {
        let evaluation = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex, sessionID: sessionID, snapshot: snapshot([])
        )
        #expect(restrictions(evaluation) == [.missingMeasurement])
        #expect(evaluation.estimate == nil)
        #expect(evaluation.bodyMassIndexInputs == nil)
    }

    @Test func refusesConflictingWeightSamplesButAcceptsIdenticalOnes() throws {
        let conflicting = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex,
            sessionID: sessionID,
            snapshot: snapshot([observation(.weight, 70, unit: .kilogram), observation(.weight, 71, unit: .kilogram)])
        )
        #expect(restrictions(conflicting) == [.missingMeasurement])
        #expect(try flags(conflicting).map(\.rawValue) == ["conflicting-weight-samples"])
        let identical = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex,
            sessionID: sessionID,
            snapshot: snapshot([observation(.weight, 70, unit: .kilogram), observation(.weight, 70, unit: .kilogram)])
        )
        guard case .available = identical.outcome else { Issue.record("unavailable"); return }
        #expect(identical.estimate?.inputs.observationIDs.count == 2)
    }

    @Test func sameWeightInPoundsAndKilogramsIsNotAConflict() throws {
        let pounds = 154.3
        let kilograms = pounds * 0.45359237
        let same = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex,
            sessionID: sessionID,
            snapshot: snapshot([observation(.weight, pounds, unit: .pound), observation(.weight, kilograms, unit: .kilogram)])
        )
        guard case .available = same.outcome else { Issue.record("unavailable"); return }
        let apart = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex,
            sessionID: sessionID,
            snapshot: snapshot([observation(.weight, 70, unit: .kilogram), observation(.weight, 70.1, unit: .kilogram)])
        )
        #expect(try flags(apart).map(\.rawValue) == ["conflicting-weight-samples"])
    }

    @Test func guardsInvalidWeightsAndNonFiniteResults() throws {
        let zero = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex, sessionID: sessionID, snapshot: snapshot([observation(.weight, 0, unit: .kilogram)])
        )
        #expect(restrictions(zero) == [.missingMeasurement])
        let negative = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex, sessionID: sessionID, snapshot: snapshot([observation(.weight, -5, unit: .kilogram)])
        )
        #expect(restrictions(negative) == [.missingMeasurement])
        let overflow = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex,
            sessionID: sessionID,
            snapshot: snapshot([observation(.weight, 70, unit: .kilogram)], height: 1e-200)
        )
        #expect(restrictions(overflow) == [.invalidHeight])
        #expect(try flags(overflow).map(\.rawValue) == ["non-finite-result"])
    }

    @Test func refusesObservationsFromAnotherSession() throws {
        let evaluation = try EquationRegistry.v1.evaluate(
            EquationRegistry.bodyMassIndex,
            sessionID: sessionID,
            snapshot: snapshot([observation(.weight, 70, unit: .kilogram), observation(.weight, 70, unit: .kilogram, session: otherSessionID)])
        )
        #expect(restrictions(evaluation) == [.missingMeasurement])
        #expect(try flags(evaluation).map(\.rawValue) == ["foreign-session-observation"])
    }
}

@Suite struct ImpedanceModelTests {
    @Test func footToFootMagnitudeOnlyDeviceIsRefusedForKyle() throws {
        let caps = try capabilities(path: .known(.footToFoot), hertz: [50_000], components: [.magnitude])
        let magnitude = try observation(.impedanceMagnitude, 480, unit: .ohm)
        let evaluation = try EquationRegistry.v1.evaluate(
            EquationRegistry.kyle, sessionID: sessionID, snapshot: snapshot([magnitude], caps: caps)
        )
        #expect(restrictions(evaluation) == [.incompatibleTopology, .missingMeasurement, .unsupportedModel])
        #expect(try flags(evaluation).map(\.rawValue) == ["magnitude-is-not-resistance-or-reactance"])
        #expect(evaluation.estimate?.inputs.observationIDs == [magnitude.id])
    }

    @Test func compatibleSignalsStillWaitForVerifiedEvidence() throws {
        let caps = try capabilities(path: .known(.handToFoot), hertz: [50_000], components: [.resistance, .reactance])
        let evaluation = try EquationRegistry.v1.evaluate(
            EquationRegistry.kyle,
            sessionID: sessionID,
            snapshot: snapshot([observation(.resistance, 500, unit: .ohm), observation(.reactance, 60, unit: .ohm)], caps: caps)
        )
        #expect(restrictions(evaluation) == [.unsupportedModel])
    }

    @Test func wrongFrequencyAndUnknownCapabilitiesAreRefused() throws {
        let wrong = try capabilities(path: .known(.handToFoot), hertz: [5_000], components: [.resistance, .reactance])
        let wrongFrequency = try EquationRegistry.v1.evaluate(
            EquationRegistry.kyle,
            sessionID: sessionID,
            snapshot: snapshot([observation(.resistance, 500, unit: .ohm), observation(.reactance, 60, unit: .ohm)], caps: wrong)
        )
        #expect(restrictions(wrongFrequency) == [.incompatibleFrequency, .unsupportedModel])
        let unknown = try capabilities(path: .unknown, hertz: nil, components: nil)
        let unknownEvaluation = try EquationRegistry.v1.evaluate(
            EquationRegistry.kyle, sessionID: sessionID, snapshot: snapshot([observation(.resistance, 500, unit: .ohm)], caps: unknown)
        )
        #expect(restrictions(unknownEvaluation) == [.incompatibleTopology, .incompatibleFrequency, .missingMeasurement, .unsupportedModel])
        let absent = try EquationRegistry.v1.evaluate(
            EquationRegistry.kyle, sessionID: sessionID, snapshot: snapshot([observation(.resistance, 500, unit: .ohm)])
        )
        #expect(restrictions(absent).isSuperset(of: [.incompatibleTopology, .incompatibleFrequency, .unsupportedModel]))
    }

    @Test func spectroscopyModelsNeedMultipleFrequenciesAndStayUnavailable() throws {
        let single = try capabilities(path: .known(.handToFoot), hertz: [50_000], components: [.resistance, .reactance])
        let observations = try [observation(.resistance, 500, unit: .ohm), observation(.reactance, 60, unit: .ohm)]
        for model in [EquationRegistry.moissl, EquationRegistry.chamney] {
            let evaluation = try EquationRegistry.v1.evaluate(model, sessionID: sessionID, snapshot: snapshot(observations, caps: single))
            #expect(restrictions(evaluation) == [.incompatibleFrequency, .unsupportedModel])
        }
        let multiple = try capabilities(path: .known(.handToFoot), hertz: [5_000, 50_000, 500_000], components: [.resistance, .reactance])
        let evaluation = try EquationRegistry.v1.evaluate(
            EquationRegistry.moissl, sessionID: sessionID, snapshot: snapshot(observations, caps: multiple)
        )
        #expect(restrictions(evaluation) == [.unsupportedModel])
    }

    @Test func verifiedImpedanceEntryWithMatchingCapabilitiesStillReportsAReason() throws {
        let entry = EquationEntry(
            model: EquationRegistry.kyle,
            metric: .fatFreeMass,
            evidence: .verified,
            calculation: .notImplemented,
            requirement: SignalRequirement(electrodePath: .handToFoot, frequencyHertz: 50_000, components: [.resistance, .reactance]),
            population: "Synthetic",
            citations: []
        )
        let registry = try EquationRegistry(entries: [entry])
        let caps = try capabilities(path: .known(.handToFoot), hertz: [50_000], components: [.resistance, .reactance])
        let evaluation = try registry.evaluate(
            EquationRegistry.kyle,
            sessionID: sessionID,
            snapshot: snapshot([observation(.resistance, 500, unit: .ohm), observation(.reactance, 60, unit: .ohm)], caps: caps)
        )
        #expect(restrictions(evaluation) == [.unsupportedModel])
    }

    @Test func athleteAndUnregisteredModelsAreUnsupported() throws {
        let caps = try capabilities(path: .known(.handToFoot), hertz: [50_000], components: [.resistance, .reactance])
        let input = try snapshot([observation(.resistance, 500, unit: .ohm), observation(.reactance, 60, unit: .ohm)], caps: caps)
        let matias = try EquationRegistry.v1.evaluate(EquationRegistry.matias, sessionID: sessionID, snapshot: input)
        #expect(restrictions(matias) == [.unsupportedModel])
        let foreign = ModelIdentity(identifier: try Identifier("myohm-unknown"), version: try Identifier("1"))
        let refused = try EquationRegistry.v1.evaluate(foreign, sessionID: sessionID, snapshot: input)
        #expect(restrictions(refused) == [.unsupportedModel])
        #expect(try flags(refused).map(\.rawValue) == ["unregistered-model"])
        #expect(refused.citations.isEmpty)
    }

    @Test func everyUnverifiedEntryCitesRepositoryEvidence() throws {
        let unverified = EquationRegistry.v1.entries.filter { $0.evidence == .unverified }
        #expect(unverified.count == 12)
        for entry in unverified {
            #expect(!entry.citations.isEmpty)
            #expect(!entry.population.isEmpty)
        }
    }
}
