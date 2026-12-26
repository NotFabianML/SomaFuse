import Foundation
import SomaFuseCore
import SomaFuseScience

enum SummaryKind: CaseIterable {
    case bmi
    case bodyFat
    case fatMass
    case fatFreeMass
    case bodyWater
    case skeletalMuscle
    case restingEnergy
    case referenceWeight

    var primaryMetric: Metric {
        switch self {
        case .bmi: .bodyMassIndex
        case .bodyFat: .bodyFatPercentage
        case .fatMass: .fatMass
        case .fatFreeMass: .fatFreeMass
        case .bodyWater: .bodyWaterPercentage
        case .skeletalMuscle: .skeletalMuscleMass
        case .restingEnergy: .restingEnergy
        case .referenceWeight: .referenceWeight
        }
    }

    var metrics: [Metric] { self == .bodyWater ? [.bodyWaterPercentage, .totalBodyWater] : [primaryMetric] }

    var name: LocalizedStringResource {
        switch self {
        case .bmi: "BMI"
        case .bodyFat: "Body fat"
        case .fatMass: "Fat mass"
        case .fatFreeMass: "Fat-free mass"
        case .bodyWater: "Body water"
        case .skeletalMuscle: "Skeletal muscle"
        case .restingEnergy: "Resting energy"
        case .referenceWeight: "Reference weight"
        }
    }

    var meaning: LocalizedStringResource {
        switch self {
        case .bmi: "Your weight relative to your height."
        case .bodyFat: "Share of your weight that is fat."
        case .fatMass: "The weight of the fat in your body."
        case .fatFreeMass: "Everything in your body that is not fat."
        case .bodyWater: "Share of your weight that is water."
        case .skeletalMuscle: "The weight of the muscles you move."
        case .restingEnergy: "Calories your body uses in a day at rest."
        case .referenceWeight: "The weight that gives a BMI of 22 at your height. It is not a target."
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

extension LabEntry {
    var shortName: String {
        model.identifier.rawValue.split(separator: "-").first.map { $0.capitalized } ?? model.identifier.rawValue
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

struct SummaryCard: Identifiable {
    let kind: SummaryKind
    let estimates: [LabEntry]
    let alternative: LabEntry?
    let detail: [LabEntry]

    var id: SummaryKind { kind }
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
            let candidates = available.filter { $0.metric == kind.primaryMetric }
            if !candidates.isEmpty {
                let estimates = candidates.sorted { $0.model.identifier.rawValue < $1.model.identifier.rawValue }
                let alternative = available.first { $0.metric != kind.primaryMetric }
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
