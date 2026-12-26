import Foundation
import SomaFuseCore
import SomaFuseScience

enum SummaryKind: CaseIterable {
    case bodyScore
    case bmi
    case bodyFat
    case muscleMass
    case bodyWater
    case protein
    case restingEnergy
    case visceralFat
    case boneMass
    case metabolicAge
    case referenceWeight
    case bodyType
    case skeletalMuscle
    case fatFreeMass
    case fatMass
    case fatFreeMassIndex
    case fatMassIndex

    var isResearchOnly: Bool {
        switch self {
        case .skeletalMuscle, .fatFreeMass, .fatMass, .fatFreeMassIndex, .fatMassIndex: true
        default: false
        }
    }

    var primaryMetrics: [Metric] {
        switch self {
        case .bodyScore: [.bodyScore]
        case .bmi: [.bodyMassIndex]
        case .bodyFat: [.bodyFatPercentage]
        case .muscleMass: [.muscleMass]
        case .bodyWater: [.bodyWaterPercentage]
        case .protein: [.proteinPercentage]
        case .restingEnergy: [.restingEnergy]
        case .visceralFat: [.visceralFatLevel]
        case .boneMass: [.boneMass]
        case .metabolicAge: [.metabolicAge]
        case .referenceWeight: [.referenceWeight]
        case .bodyType: [.bodyType]
        case .skeletalMuscle: [.skeletalMuscleMass]
        case .fatFreeMass: [.fatFreeMass, .leanBodyMass]
        case .fatMass: [.fatMass]
        case .fatFreeMassIndex: [.fatFreeMassIndex]
        case .fatMassIndex: [.fatMassIndex]
        }
    }

    var metrics: [Metric] { self == .bodyWater ? primaryMetrics + [.totalBodyWater] : primaryMetrics }

    var name: LocalizedStringResource {
        switch self {
        case .bodyScore: "Body score"
        case .bmi: "BMI"
        case .bodyFat: "Body fat"
        case .muscleMass: "Muscle"
        case .bodyWater: "Body water"
        case .protein: "Protein"
        case .restingEnergy: "Basal metabolism"
        case .visceralFat: "Visceral fat"
        case .boneMass: "Bone mass"
        case .metabolicAge: "Metabolic age"
        case .referenceWeight: "Ideal weight"
        case .bodyType: "Body type"
        case .skeletalMuscle: "Skeletal muscle"
        case .fatFreeMass: "Fat-free mass"
        case .fatMass: "Fat mass"
        case .fatFreeMassIndex: "Fat-free mass index"
        case .fatMassIndex: "Fat mass index"
        }
    }

    var meaning: LocalizedStringResource {
        switch self {
        case .bodyScore: "An overall score from 0 to 100 that the stock app gives your body composition."
        case .bmi: "Your weight relative to your height."
        case .bodyFat: "Share of your weight that is fat."
        case .muscleMass: "The weight of the muscle in your body."
        case .bodyWater: "Share of your weight that is water."
        case .protein: "Share of your weight that is protein."
        case .restingEnergy: "Calories your body uses in a day at rest."
        case .visceralFat: "Fat around your organs, as a level from the stock app."
        case .boneMass: "The weight of the minerals in your bones."
        case .metabolicAge: "The age at which a typical body would burn as much at rest as yours."
        case .referenceWeight: "A reference weight for your height. It is not a target."
        case .bodyType: "The stock app's description of your build, from your fat and muscle."
        case .skeletalMuscle: "The weight of the muscles you move."
        case .fatFreeMass: "Everything in your body that is not fat."
        case .fatMass: "The weight of the fat in your body."
        case .fatFreeMassIndex: "Fat-free mass relative to your height."
        case .fatMassIndex: "Fat mass relative to your height."
        }
    }

    var identifier: String { String(describing: self) }
}

enum UnavailableReason: Int, Comparable {
    case addHeight
    case addBirthDateAndSex
    case addBirthDate
    case addSex
    case weighBarefoot
    case addReading
    case moreElectrodes
    case notAvailable

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    var text: LocalizedStringResource {
        switch self {
        case .addHeight: "Add your height in Profile"
        case .addBirthDateAndSex: "Add your birth date and sex in Profile"
        case .addBirthDate: "Add your birth date in Profile"
        case .addSex: "Add your sex in Profile"
        case .weighBarefoot: "Weigh barefoot on the scale"
        case .addReading: "Add a reading on Today"
        case .moreElectrodes: "Needs a scale with more electrodes"
        case .notAvailable: "Not available for your readings yet"
        }
    }
}

extension StockCategory {
    var label: LocalizedStringResource {
        switch self {
        case .veryLow: "Very low"
        case .low: "Low"
        case .normal: "Normal"
        case .high: "High"
        case .veryHigh: "Very high"
        case .severe: "Severe"
        case .veryBad: "Very bad"
        case .bad: "Bad"
        case .good: "Good"
        case .better: "Better"
        }
    }
}

extension StockBodyType {
    var label: LocalizedStringResource {
        switch self {
        case .obese: "Obese"
        case .overweight: "Overweight"
        case .thickSet: "Thick-set"
        case .lackExercise: "Lack of exercise"
        case .balanced: "Balanced"
        case .balancedMuscular: "Balanced muscular"
        case .skinny: "Skinny"
        case .balancedSkinny: "Balanced skinny"
        case .skinnyMuscular: "Skinny muscular"
        }
    }
}

extension ModelIdentity {
    var shortName: String {
        identifier.rawValue.split(separator: "-").first.map { $0.capitalized } ?? identifier.rawValue
    }
}

extension LabEntry {
    var shortName: String { model.shortName }

    var stockFormulas: MiFitStockFormulas? {
        guard let weight, let heightCentimeters, let ageYears, let sex else { return nil }
        return MiFitStockFormulas(MiFitStockInputs(
            weightKilograms: weight.converted(to: .kilograms).value,
            heightCentimeters: heightCentimeters,
            ageYears: Double(ageYears),
            isMale: sex == .male,
            impedanceOhms: impedanceOhms ?? 0
        ))
    }

    var summaryReason: UnavailableReason? {
        restrictions.map { restriction in
            switch restriction {
            case .missingProfile where hasFlag("age-not-set") && hasFlag("sex-not-set"): .addBirthDateAndSex
            case .missingProfile where hasFlag("age-not-set"): .addBirthDate
            case .missingProfile where hasFlag("sex-not-set"): .addSex
            case .missingProfile, .invalidHeight: .addHeight
            case .missingMeasurement: inputs.contains(.impedance) ? .weighBarefoot : .addReading
            case .incompatibleTopology, .incompatibleFrequency: .moreElectrodes
            case .unsupportedModel, .implausibleImpedance: .notAvailable
            }
        }.min()
    }
}

struct SummaryBand {
    let range: StockRange
    let value: Double
}

struct SummaryCard: Identifiable {
    let kind: SummaryKind
    let estimates: [LabEntry]
    let alternative: LabEntry?
    let detail: [LabEntry]

    var id: SummaryKind { kind }

    var stock: LabEntry? { estimates.first(where: \.isStock) }

    var band: SummaryBand? {
        if kind == .bmi, let value = estimates.first?.result { return SummaryBand(range: .bodyMassIndex, value: value) }
        guard let stock, let value = stock.result, let range = stock.stockFormulas?.range(for: stock.metric) else { return nil }
        return SummaryBand(range: range, value: value)
    }
}

struct UnavailableRow: Identifiable {
    let reason: UnavailableReason
    let kinds: [SummaryKind]

    var id: UnavailableReason { reason }
}

struct LabSummary {
    let cards: [SummaryCard]
    let unavailable: [UnavailableRow]
    let weight: Measurement<UnitMass>?
    let weightIsMeasured: Bool
    let impedanceOhms: Double?

    init(entries: [LabEntry]) {
        var cards: [SummaryCard] = []
        var reasons: [UnavailableReason: [SummaryKind]] = [:]
        for kind in SummaryKind.allCases {
            let matching = entries.filter { kind.metrics.contains($0.metric) }
            let available = matching.filter { $0.result != nil }
            let candidates = available.filter { kind.primaryMetrics.contains($0.metric) }
            if !candidates.isEmpty {
                let estimates = candidates.sorted { ($0.isStock ? 0 : 1, $0.model.identifier.rawValue) < ($1.isStock ? 0 : 1, $1.model.identifier.rawValue) }
                let alternative = available.first { !kind.primaryMetrics.contains($0.metric) }
                cards.append(SummaryCard(kind: kind, estimates: estimates, alternative: alternative, detail: available))
            } else if let reason = matching.compactMap(\.summaryReason).min() {
                reasons[reason, default: []].append(kind)
            }
        }
        self.cards = cards
        unavailable = reasons.keys.sorted().map { UnavailableRow(reason: $0, kinds: reasons[$0] ?? []) }
        let weighed = entries.first { $0.weight != nil }
        weight = weighed?.weight
        weightIsMeasured = weighed?.weightIsMeasured ?? false
        impedanceOhms = entries.compactMap(\.impedanceOhms).first
    }
}
