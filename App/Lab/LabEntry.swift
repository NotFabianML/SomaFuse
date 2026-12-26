import Foundation
import SomaFuseCore
import SomaFuseScience
import SomaFuseStorage

struct LabEntry: Identifiable, Hashable {
    let model: ModelIdentity
    let metric: Metric
    let evidence: EvidenceStatus
    let result: Double?
    let previousValue: Double?
    let previousReadings: Readings?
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
    var isVerified: Bool { evidence == .verified }
    var isStock: Bool { evidence == .stockCompatible }

    struct HistoryRow: Hashable {
        static let limit = 20

        let value: Double
        let version: Identifier
        let revision: ProfileRevisionID?
        let date: Date
        let measuredAt: Date?
        let evidence: EvidenceStatus?
        let readings: Readings
        let observationCount: Int
        let assumptions: [String]?
        var hasRecordedInputs = true
        var modelChanged = false
        var profileChanged = false
    }

    static func entries(
        sessions: [StoredSession],
        profile: Profile?,
        profiles: [ProfileRevisionID: Profile] = [:],
        registry: EquationRegistry = .v1
    ) -> [LabEntry] {
        let latest = sessions.first
        let observations = latest?.observations ?? []
        let snapshot = InputSnapshot(profile: profile, observations: observations)
        let sessionID = latest?.session.id ?? UUID()
        let previous = sessions.dropFirst().first
        let previousSnapshot = previous.map { InputSnapshot(profile: profile, observations: $0.observations) }
        let previousReadings = previous.map {
            Readings(observations: $0.observations, profile: nil, used: [.weight, .impedance])
        }
        return registry.entries.compactMap { entry in
            let readings = Readings(
                observations: registry.consumedObservations(entry, sessionID: sessionID, in: observations),
                profile: profile,
                used: entry.inputs
            )
            guard let evaluation = try? registry.evaluate(entry.model, sessionID: sessionID, snapshot: snapshot) else { return nil }
            let previousValue: Double?
            if case .available = evaluation.outcome,
               let previous, let previousSnapshot,
               let comparison = try? registry.evaluate(entry.model, sessionID: previous.session.id, snapshot: previousSnapshot),
               case .available(let quantity) = comparison.outcome {
                previousValue = quantity.value.value
            } else {
                previousValue = nil
            }
            let stored = sessions.flatMap { session in
                session.estimates.compactMap { estimate -> HistoryRow? in
                    guard estimate.model.identifier == entry.model.identifier,
                          session.session.id != sessionID || estimate.model != entry.model || estimate.inputs.profileRevision != profile?.revision,
                          case .available(let quantity) = estimate.outcome
                    else { return nil }
                    let used = estimate.inputs.profileRevision.flatMap { profiles[$0] }
                    let stored = registry.entries.first { $0.model == estimate.model }
                    let recorded = session.observations.filter { estimate.inputs.observationIDs.contains($0.id) }
                    let usedInputs = (stored ?? entry).inputs
                    let needsProfile = !Set(usedInputs).isDisjoint(with: [.height, .age, .sex])
                    return HistoryRow(
                        value: quantity.value.value,
                        version: estimate.model.version,
                        revision: estimate.inputs.profileRevision,
                        date: max(session.session.time.instant, used?.createdAt ?? .distantPast),
                        measuredAt: session.session.time.instant,
                        evidence: stored?.evidence,
                        readings: Readings(observations: recorded, profile: used, used: usedInputs),
                        observationCount: estimate.inputs.observationIDs.count,
                        assumptions: estimate.assumptions,
                        hasRecordedInputs: recorded.count == estimate.inputs.observationIDs.count && (!needsProfile || used != nil)
                    )
                }
            }
            return LabEntry(entry: entry, evaluation: evaluation, previousValue: previousValue, previousReadings: previousReadings, profile: profile, readings: readings, latest: latest, stored: stored)
        }
    }

    private init(entry: EquationEntry, evaluation: EquationEvaluation, previousValue: Double?, previousReadings: Readings?, profile: Profile?, readings: Readings, latest: StoredSession?, stored: [HistoryRow]) {
        model = entry.model
        metric = entry.metric
        evidence = entry.evidence
        self.previousValue = previousValue
        self.previousReadings = previousReadings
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
        weight = readings.weight
        heightCentimeters = readings.heightCentimeters
        ageYears = readings.ageYears
        sex = readings.sex
        impedanceOhms = readings.impedanceOhms
        let measuredAt = latest?.session.time.instant
        let current = result.map {
            HistoryRow(
                value: $0,
                version: entry.model.version,
                revision: profile?.revision,
                date: max(measuredAt ?? .distantPast, profile?.createdAt ?? .distantPast),
                measuredAt: measuredAt,
                evidence: entry.evidence,
                readings: readings,
                observationCount: evaluation.estimate?.inputs.observationIDs.count ?? 0,
                assumptions: evaluation.assumptions
            )
        }
        history = Self.annotated(Array(([current].compactMap { $0 } + stored).sorted { $0.date > $1.date }.prefix(HistoryRow.limit)))
    }

    struct Readings: Hashable {
        let weight: Measurement<UnitMass>?
        let weightIsMeasured: Bool
        let heightCentimeters: Double?
        let ageYears: Int?
        let sex: BiologicalSex?
        let impedanceOhms: Double?

        init(observations: [Observation], profile: Profile?, used: [EquationInput]) {
            let weightReading = observations.first { $0.metric == .weight }
            weightIsMeasured = weightReading?.origin == .measured
            if used.contains(.weight), let weightReading, case .scalar(let raw) = weightReading.input, let unit = weightReading.inputUnit.mass {
                weight = Measurement(value: raw.value, unit: unit)
            } else {
                weight = nil
            }
            heightCentimeters = used.contains(.height) ? profile?.inputs.heightCentimeters : nil
            let date = observations.map(\.source.acquiredAt).max()
            ageYears = used.contains(.age) ? date.flatMap { profile?.inputs.ageYears(at: $0) } : nil
            sex = used.contains(.sex) ? profile?.inputs.sex : nil
            if used.contains(.impedance), case .scalar(let ohms)? = EquationRegistry.impedanceReading(in: observations)?.value {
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
        case .boneMass: "Bone mass"
        case .leanBodyMass: "Lean body mass"
        case .proteinPercentage: "Protein share of weight"
        case .visceralFatLevel: "Visceral fat level"
        case .metabolicAge: "Metabolic age"
        case .bodyType: "Body type"
        case .bodyScore: "Body score"
        case .fatFreeMassIndex: "Fat-free mass index"
        case .fatMassIndex: "Fat mass index"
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
        case .bodyMassIndex, .fatFreeMassIndex, .fatMassIndex: "kg/m²"
        case .bodyFatPercentage, .bodyWaterPercentage, .proteinPercentage: "%"
        case .visceralFatLevel, .bodyType: "level"
        case .metabolicAge: "years"
        case .bodyScore: "points"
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

extension EvidenceStatus {
    var label: LocalizedStringResource {
        switch self {
        case .verified: "Verified formula"
        case .unverified: "Unverified research estimate"
        case .stockCompatible: "Stock app compatible"
        }
    }

    var symbol: String {
        switch self {
        case .verified: "checkmark.seal"
        case .unverified: "flask"
        case .stockCompatible: "scalemass"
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
    case bodyScore
    case muscleMass
    case proteinPercentage
    case visceralFat
    case boneMass
    case metabolicAge
    case bodyType
    case massIndexes

    var title: LocalizedStringResource {
        switch self {
        case .bodyScore: "Body score"
        case .bodyMassIndex: "Body mass index"
        case .composition: "Fat-free mass, fat mass and fat %"
        case .muscleMass: "Muscle mass"
        case .bodyWater: "Body water"
        case .proteinPercentage: "Protein"
        case .restingEnergy: "Resting energy"
        case .visceralFat: "Visceral fat"
        case .boneMass: "Bone mass"
        case .metabolicAge: "Metabolic age"
        case .referenceWeight: "Reference weight"
        case .bodyType: "Body type"
        case .skeletalMuscle: "Skeletal muscle"
        case .massIndexes: "Fat-free and fat mass indexes"
        }
    }

    func contains(_ metric: Metric) -> Bool {
        switch self {
        case .bodyScore: metric == .bodyScore
        case .bodyMassIndex: metric == .bodyMassIndex
        case .composition: [.fatFreeMass, .fatMass, .bodyFatPercentage, .leanBodyMass].contains(metric)
        case .muscleMass: metric == .muscleMass
        case .bodyWater: [.totalBodyWater, .bodyWaterPercentage].contains(metric)
        case .proteinPercentage: metric == .proteinPercentage
        case .restingEnergy: metric == .restingEnergy
        case .visceralFat: metric == .visceralFatLevel
        case .boneMass: metric == .boneMass
        case .metabolicAge: metric == .metabolicAge
        case .referenceWeight: metric == .referenceWeight
        case .bodyType: metric == .bodyType
        case .skeletalMuscle: metric == .skeletalMuscleMass
        case .massIndexes: [.fatFreeMassIndex, .fatMassIndex].contains(metric)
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
