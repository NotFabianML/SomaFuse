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
    let history: [HistoryRow]

    var id: ModelIdentity { model }

    struct HistoryRow: Hashable {
        let value: Double
        let version: Identifier
        let revision: ProfileRevisionID?
        let heightCentimeters: Double?
        let date: Date?
        var modelChanged = false
        var profileChanged = false
    }

    static func entries(
        latest: StoredSession?,
        profile: Profile?,
        profiles: [ProfileRevisionID: Profile] = [:],
        registry: EquationRegistry = .v1
    ) -> [LabEntry] {
        let snapshot = InputSnapshot(profile: profile, observations: latest?.observations ?? [])
        let sessionID = latest?.session.id ?? UUID()
        return registry.entries.compactMap { entry in
            guard let evaluation = try? registry.evaluate(entry.model, sessionID: sessionID, snapshot: snapshot) else { return nil }
            let stored = (latest?.estimates ?? []).compactMap { estimate -> HistoryRow? in
                guard estimate.model.identifier == entry.model.identifier,
                      estimate.model != entry.model || estimate.inputs.profileRevision != profile?.revision,
                      case .available(let quantity) = estimate.outcome
                else { return nil }
                let used = estimate.inputs.profileRevision.flatMap { profiles[$0] }
                return HistoryRow(
                    value: quantity.value.value,
                    version: estimate.model.version,
                    revision: estimate.inputs.profileRevision,
                    heightCentimeters: used?.inputs.heightCentimeters,
                    date: used?.createdAt
                )
            }
            return LabEntry(entry: entry, evaluation: evaluation, profile: profile, stored: stored)
        }
    }

    private init(entry: EquationEntry, evaluation: EquationEvaluation, profile: Profile?, stored: [HistoryRow]) {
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
        let height = inputs?.heightCentimeters.value
        heightCentimeters = height
        let current = result.map {
            HistoryRow(value: $0, version: entry.model.version, revision: profile?.revision, heightCentimeters: height, date: profile?.createdAt)
        }
        history = Self.annotated((stored + [current].compactMap { $0 }).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) })
    }

    private static func annotated(_ rows: [HistoryRow]) -> [HistoryRow] {
        rows.enumerated().map { index, row in
            guard rows.indices.contains(index + 1) else { return row }
            var row = row
            row.modelChanged = row.version != rows[index + 1].version
            row.profileChanged = row.revision != rows[index + 1].revision
            return row
        }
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
