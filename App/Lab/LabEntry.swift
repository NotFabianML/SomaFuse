import Foundation
import SomaFuseCore
import SomaFuseScience
import SomaFuseStorage

struct LabEntry: Identifiable, Hashable {
    let model: ModelIdentity
    let metric: Metric
    let isVerified: Bool
    let result: Double?
    let restrictions: [Restriction]
    let weight: Measurement<UnitMass>?
    let heightCentimeters: Double?
    let citations: [Citation]
    let earlier: [EarlierResult]

    var id: ModelIdentity { model }

    struct EarlierResult: Hashable {
        let value: Double
        let heightCentimeters: Double?
        let profileSavedAt: Date?
    }

    static func entries(
        latest: StoredSession?,
        profile: Profile?,
        profiles: [ProfileRevisionID: Profile] = [:],
        registry: EquationRegistry = .v1
    ) -> [LabEntry] {
        let snapshot = InputSnapshot(profile: profile, observations: latest?.observations ?? [], capabilities: nil)
        let sessionID = latest?.session.id ?? UUID()
        return registry.entries.compactMap { entry in
            guard let evaluation = try? registry.evaluate(entry.model, sessionID: sessionID, snapshot: snapshot) else { return nil }
            let earlier = (latest?.estimates ?? []).compactMap { estimate -> EarlierResult? in
                guard estimate.model == entry.model,
                      estimate.inputs.profileRevision != profile?.revision,
                      case .available(let quantity) = estimate.outcome
                else { return nil }
                let used = estimate.inputs.profileRevision.flatMap { profiles[$0] }
                return EarlierResult(value: quantity.value.value, heightCentimeters: used?.inputs.heightCentimeters, profileSavedAt: used?.createdAt)
            }
            return LabEntry(entry: entry, evaluation: evaluation, earlier: earlier.sorted { ($0.profileSavedAt ?? .distantPast) > ($1.profileSavedAt ?? .distantPast) })
        }
    }

    private init(entry: EquationEntry, evaluation: EquationEvaluation, earlier: [EarlierResult]) {
        self.earlier = earlier
        model = entry.model
        metric = entry.metric
        isVerified = entry.evidence == .verified
        citations = evaluation.citations.isEmpty ? entry.citations : evaluation.citations
        switch evaluation.outcome {
        case .available(let quantity):
            result = quantity.value.value
            restrictions = []
        case .unavailable(let reason):
            result = nil
            restrictions = reason.restrictions.sorted { $0.rawValue < $1.rawValue }
        }
        let inputs = evaluation.bodyMassIndexInputs
        if let inputs, case .scalar(let raw) = inputs.rawWeight, let unit = inputs.rawWeightUnit.mass {
            weight = Measurement(value: raw.value, unit: unit)
        } else {
            weight = nil
        }
        heightCentimeters = inputs?.heightCentimeters.value
    }
}

extension Metric {
    var label: LocalizedStringResource {
        switch self {
        case .weight: "Weight"
        case .bodyMassIndex: "BMI"
        case .bodyFatPercentage: "Body fat"
        case .fatFreeMass: "Fat-free mass"
        case .muscleMass: "Muscle mass"
        case .impedanceMagnitude: "Impedance"
        case .resistance: "Resistance"
        case .reactance: "Reactance"
        case .phaseAngle: "Phase angle"
        }
    }
}

extension Restriction {
    var explanation: LocalizedStringResource {
        switch self {
        case .missingProfile: "Add your height in Profile."
        case .invalidHeight: "Add a valid height in Profile."
        case .missingMeasurement: "Needs a measurement the latest reading does not have."
        case .incompatibleTopology: "Needs a different electrode path than this scale uses."
        case .incompatibleFrequency: "Needs a different measurement frequency."
        case .unsupportedModel: "Not validated for use in SomaFuse yet."
        }
    }
}

extension Restriction {
    var needsHeight: Bool { self == .missingProfile || self == .invalidHeight }
}
