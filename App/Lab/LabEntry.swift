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
    let ageYears: Int?
    let sex: BiologicalSex?
    let impedanceOhms: Double?
    let inputs: [EquationInput]
    let formula: String
    let population: String
    let publishedError: String?
    let weightIsMeasured: Bool
    let assumptions: [String]
    let qualityFlags: Set<Identifier>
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
        let observations = latest?.observations ?? []
        let snapshot = InputSnapshot(profile: profile, observations: observations)
        let sessionID = latest?.session.id ?? UUID()
        return registry.entries.compactMap { entry in
            let readings = Readings(
                observations: registry.consumedObservations(entry, sessionID: sessionID, in: observations),
                profile: profile
            )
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
            return LabEntry(entry: entry, evaluation: evaluation, profile: profile, readings: readings, stored: stored)
        }
    }

    private init(entry: EquationEntry, evaluation: EquationEvaluation, profile: Profile?, readings: Readings, stored: [HistoryRow]) {
        model = entry.model
        metric = entry.metric
        isVerified = entry.evidence == .verified
        citations = evaluation.citations.isEmpty ? entry.citations : evaluation.citations
        switch evaluation.outcome {
        case .available(let quantity):
            result = quantity.value.value
            restrictions = []
            qualityFlags = []
        case .unavailable(let reason):
            result = nil
            restrictions = reason.restrictions.sorted { $0.rawValue < $1.rawValue }
            qualityFlags = reason.qualityFlags
        }
        inputs = entry.inputs
        formula = entry.formula
        population = entry.population
        publishedError = entry.publishedError
        weightIsMeasured = readings.weightIsMeasured
        assumptions = evaluation.assumptions
        weight = inputs.contains(.weight) ? readings.weight : nil
        let height = inputs.contains(.height) ? readings.heightCentimeters : nil
        heightCentimeters = height
        ageYears = inputs.contains(.age) ? readings.ageYears : nil
        sex = inputs.contains(.sex) ? readings.sex : nil
        impedanceOhms = inputs.contains(.impedance) ? readings.impedanceOhms : nil
        let current = result.map {
            HistoryRow(value: $0, version: entry.model.version, revision: profile?.revision, heightCentimeters: height, date: profile?.createdAt)
        }
        history = Self.annotated((stored + [current].compactMap { $0 }).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) })
    }

    private struct Readings {
        let weight: Measurement<UnitMass>?
        let weightIsMeasured: Bool
        let heightCentimeters: Double?
        let ageYears: Int?
        let sex: BiologicalSex?
        let impedanceOhms: Double?

        init(observations: [Observation], profile: Profile?) {
            let weightReading = observations.first { $0.metric == .weight }
            weightIsMeasured = weightReading?.origin == .measured
            if let weightReading, case .scalar(let raw) = weightReading.input, let unit = weightReading.inputUnit.mass {
                weight = Measurement(value: raw.value, unit: unit)
            } else {
                weight = nil
            }
            heightCentimeters = profile?.inputs.heightCentimeters
            let date = observations.map(\.source.acquiredAt).max()
            ageYears = date.flatMap { profile?.inputs.ageYears(at: $0) }
            sex = profile?.inputs.sex
            if case .scalar(let ohms)? = EquationRegistry.impedanceReading(in: observations)?.value {
                impedanceOhms = ohms.value
            } else {
                impedanceOhms = nil
            }
        }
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
        case .fatMass: "Fat mass"
        case .totalBodyWater: "Total body water"
        case .bodyWaterPercentage: "Body water share of weight"
        case .muscleMass: "Muscle mass"
        case .skeletalMuscleMass: "Skeletal muscle mass"
        case .restingEnergy: "Resting energy"
        case .referenceWeight: "Reference weight at BMI 22"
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
        case .implausibleImpedance: "Impedance outside plausible range."
        }
    }
}

extension Metric {
    var unit: LocalizedStringResource {
        switch self {
        case .bodyMassIndex: "kg/m²"
        case .bodyFatPercentage, .bodyWaterPercentage: "%"
        case .totalBodyWater: "L"
        case .restingEnergy: "kcal/day"
        default: "kg"
        }
    }

    var fractionDigits: Int { self == .restingEnergy ? 0 : 1 }

    var note: LocalizedStringResource? {
        switch self {
        case .skeletalMuscleMass: "Skeletal muscle mass, not the scale vendor's muscle value."
        case .referenceWeight: "A population convention for BMI 22, not a target."
        default: nil
        }
    }
}

enum LabGroup: CaseIterable {
    case bodyMassIndex
    case composition
    case bodyWater
    case skeletalMuscle
    case restingEnergy
    case referenceWeight

    var title: LocalizedStringResource {
        switch self {
        case .bodyMassIndex: "Body mass index"
        case .composition: "Fat-free mass, fat mass and fat %"
        case .bodyWater: "Body water"
        case .skeletalMuscle: "Skeletal muscle"
        case .restingEnergy: "Resting energy"
        case .referenceWeight: "Reference weight"
        }
    }

    func contains(_ metric: Metric) -> Bool {
        switch self {
        case .bodyMassIndex: metric == .bodyMassIndex
        case .composition: [.fatFreeMass, .fatMass, .bodyFatPercentage].contains(metric)
        case .bodyWater: [.totalBodyWater, .bodyWaterPercentage].contains(metric)
        case .skeletalMuscle: metric == .skeletalMuscleMass
        case .restingEnergy: metric == .restingEnergy
        case .referenceWeight: metric == .referenceWeight
        }
    }
}

extension LabEntry {
    func hasFlag(_ name: String) -> Bool {
        qualityFlags.contains { $0.rawValue == name }
    }

    func reason(for restriction: Restriction) -> LocalizedStringResource {
        switch restriction {
        case .missingProfile where hasFlag("age-not-set") && hasFlag("sex-not-set"): "Add your birth date and sex in Profile."
        case .missingProfile where hasFlag("age-not-set"): "Add your birth date in Profile."
        case .missingProfile where hasFlag("sex-not-set"): "Add your sex in Profile."
        case .unsupportedModel where hasFlag("estimate-below-zero"): "Estimate below zero; equation not valid for these inputs."
        case .missingMeasurement where inputs.contains(.impedance): "Needs a scale reading with impedance."
        default: restriction.explanation
        }
    }
}

extension Restriction {
    var needsHeight: Bool { self == .missingProfile || self == .invalidHeight }
}
