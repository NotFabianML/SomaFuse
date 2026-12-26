import Foundation
import SomaFuseCore

extension EquationRegistry {
    func evaluateBodyMassIndex(_ entry: EquationEntry, sessionID: UUID, snapshot: InputSnapshot) throws -> EquationEvaluation {
        let weights = snapshot.observations.filter { $0.metric == .weight && $0.sessionID == sessionID }
        if let blocked = try sessionGate(entry, sessionID: sessionID, snapshot: snapshot, lineage: weights) { return blocked }

        var restrictions = Set<Restriction>()
        var flags = Set<QualityFlag>()
        let chosen = resolveWeight(weights, restrictions: &restrictions, flags: &flags)

        var height: Scalar?
        if let profile = snapshot.profile {
            if let centimeters = profile.inputs.heightCentimeters, centimeters.isFinite, centimeters > 0 {
                height = try Scalar(centimeters)
            } else {
                restrictions.insert(.invalidHeight)
                flags.insert(.heightNotSet)
            }
        } else {
            restrictions.insert(.missingProfile)
        }

        guard restrictions.isEmpty, let height, let chosen else {
            return try makeEvaluation(entry, sessionID: sessionID, snapshot: snapshot, lineage: weights, restrictions: restrictions, flags: flags)
        }

        let meters = height.value / 100
        let result = chosen.1.value / (meters * meters)
        guard result.isFinite, result > 0 else {
            return try makeEvaluation(
                entry,
                sessionID: sessionID,
                snapshot: snapshot,
                lineage: weights,
                restrictions: [.invalidHeight],
                flags: [.nonFiniteResult]
            )
        }

        let outcome = EstimateOutcome.available(Quantity(value: try Scalar(result), unit: .kilogramPerSquareMeter))
        let profileRevision = snapshot.profile?.revision
        let resolved = profileRevision.map {
            BodyMassIndexInputs(
                weightObservationID: chosen.0.id,
                rawWeight: chosen.0.input,
                rawWeightUnit: chosen.0.inputUnit,
                weightKilograms: chosen.1,
                heightCentimeters: height,
                profileRevision: $0
            )
        }
        return EquationEvaluation(
            model: entry.model,
            citations: entry.citations,
            outcome: outcome,
            estimate: try estimate(entry, sessionID: sessionID, snapshot: snapshot, lineage: weights, outcome: outcome, assumptions: entry.assumptions),
            bodyMassIndexInputs: resolved,
            assumptions: entry.assumptions
        )
    }

    func evaluateImpedance(_ entry: EquationEntry, sessionID: UUID, snapshot: InputSnapshot) throws -> EquationEvaluation {
        let relevant: Set<Metric> = [.resistance, .reactance, .impedanceMagnitude, .phaseAngle]
        let lineage = snapshot.observations.filter { relevant.contains($0.metric) && $0.sessionID == sessionID }
        if let blocked = try sessionGate(entry, sessionID: sessionID, snapshot: snapshot, lineage: lineage) { return blocked }

        var (restrictions, flags) = impedanceRestrictions(entry, lineage: lineage, snapshot: snapshot)
        restrictions.insert(.unsupportedModel)

        return try makeEvaluation(entry, sessionID: sessionID, snapshot: snapshot, lineage: lineage, restrictions: restrictions, flags: flags)
    }

    func impedanceRestrictions(_ entry: EquationEntry, lineage: [Observation], snapshot: InputSnapshot) -> (Set<Restriction>, Set<QualityFlag>) {
        let requirement = entry.requirement
        var restrictions = Set<Restriction>()
        var flags = Set<QualityFlag>()

        if let capabilities = snapshot.capabilities {
            if let required = requirement.electrodePath {
                switch capabilities.electrodePath {
                case .known(let path) where path == required: break
                case .known: restrictions.insert(.incompatibleTopology)
                case .unknown:
                    restrictions.insert(.incompatibleTopology)
                    flags.insert(.electrodePathUnknown)
                }
            }
            switch capabilities.frequencies {
            case .known(let frequencies):
                let hasRequired = requirement.frequencyHertz.map { frequencies.hertz.contains($0) } ?? true
                if !hasRequired || frequencies.hertz.count < requirement.minimumFrequencyCount {
                    restrictions.insert(.incompatibleFrequency)
                }
            case .unknown:
                if !Self.canAssumeFrequency(entry) { restrictions.insert(.incompatibleFrequency) }
                flags.insert(.frequenciesUnknown)
            }
            switch capabilities.impedanceComponents {
            case .known(let components):
                if !requirement.components.isSubset(of: components) { restrictions.insert(.missingMeasurement) }
                if components.contains(.magnitude), !requirement.components.isSubset(of: components) { flags.insert(.magnitudeOnly) }
            case .unknown:
                restrictions.insert(.missingMeasurement)
                flags.insert(.componentsUnknown)
            }
        } else {
            restrictions.formUnion([.incompatibleTopology, .incompatibleFrequency, .missingMeasurement])
            flags.insert(.capabilitiesMissing)
        }

        let metricForComponent: [ImpedanceComponent: Metric] = [.resistance: .resistance, .reactance: .reactance, .phase: .phaseAngle, .magnitude: .impedanceMagnitude]
        for component in requirement.components {
            guard let metric = metricForComponent[component] else { continue }
            let hasScalar = lineage.contains { observation in
                if observation.metric == metric, case .scalar = observation.value { return true }
                return false
            }
            if !hasScalar { restrictions.insert(.missingMeasurement) }
        }
        if lineage.contains(where: { $0.metric == .impedanceMagnitude }), !requirement.components.isEmpty, !requirement.components.contains(.magnitude),
           !(lineage.contains { $0.metric == .resistance } && lineage.contains { $0.metric == .reactance }) {
            flags.insert(.magnitudeOnly)
        }
        return (restrictions, flags)
    }

    private static func canAssumeFrequency(_ entry: EquationEntry) -> Bool {
        entry.evidence == .stockCompatible || (entry.evidence == .unverified && entry.requirement.frequencyHertz != nil)
    }

    func assumptions(for entry: EquationEntry, flags: Set<QualityFlag>) -> [String] {
        guard flags.contains(.frequenciesUnknown), entry.requirement.frequencyHertz != nil, Self.canAssumeFrequency(entry) else {
            return entry.assumptions
        }
        return entry.assumptions + ["Frequency assumed to be 50 kHz from community firmware analysis; not confirmed for this scale."]
    }

    func resolveWeight(
        _ weights: [Observation],
        restrictions: inout Set<Restriction>,
        flags: inout Set<QualityFlag>
    ) -> (Observation, Scalar)? {
        var kilograms: [(Observation, Scalar)] = []
        for weight in weights {
            if case .scalar(let value) = weight.value, value.value > 0 {
                kilograms.append((weight, value))
            } else {
                restrictions.insert(.missingMeasurement)
                if case .missing = weight.value {} else { flags.insert(.invalidWeight) }
            }
        }
        if weights.isEmpty { restrictions.insert(.missingMeasurement) }
        if Self.weightsConflict(kilograms.map(\.1.value)) {
            restrictions.insert(.missingMeasurement)
            flags.insert(.conflictingWeight)
        }
        return kilograms.min { $0.0.id.uuidString < $1.0.id.uuidString }
    }

    static let weightConflictToleranceKilograms = 1e-6

    static func weightsConflict(_ kilograms: [Double]) -> Bool {
        guard let low = kilograms.min(), let high = kilograms.max() else { return false }
        return high - low > weightConflictToleranceKilograms
    }

    func sessionGate(
        _ entry: EquationEntry,
        sessionID: UUID,
        snapshot: InputSnapshot,
        lineage: [Observation]
    ) throws -> EquationEvaluation? {
        if snapshot.observations.contains(where: { $0.sessionID != sessionID }) {
            return try makeEvaluation(
                entry, sessionID: sessionID, snapshot: snapshot, lineage: lineage,
                restrictions: [.missingMeasurement], flags: [.foreignSession]
            )
        }
        if Set(lineage.map(\.id)).count != lineage.count {
            return try makeEvaluation(
                entry, sessionID: sessionID, snapshot: snapshot, lineage: [],
                restrictions: [.missingMeasurement], flags: [.duplicateObservation]
            )
        }
        return nil
    }
}
