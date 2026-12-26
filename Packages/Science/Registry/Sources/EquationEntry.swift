import Foundation
import SomaFuseCore

public struct Citation: Hashable, Sendable {
    public let title: String
    public let url: URL

    public init(title: String, url: URL) {
        self.title = title
        self.url = url
    }
}

public enum EvidenceStatus: String, Hashable, Sendable {
    case verified
    case unverified
    case stockCompatible
}

public enum Calculation: String, Hashable, Sendable {
    case bodyMassIndex
    case wu2015FatFreeMass
    case matias2021FatFreeMass
    case wu2015FatMass
    case wu2015FatPercentage
    case watson1980TotalBodyWater
    case watson1980BodyWaterPercentage
    case janssen2000SkeletalMuscle
    case mifflinStJeor1990RestingEnergy
    case bodyMassIndex22ReferenceWeight
    case wu2015FatFreeMassIndex
    case wu2015FatMassIndex
    case cunningham1980RestingEnergy
    case miFitStockFatPercentage
    case miFitStockWaterPercentage
    case miFitStockBoneMass
    case miFitStockMuscleMass
    case miFitStockProteinPercentage
    case miFitStockVisceralFat
    case miFitStockBasalMetabolism
    case miFitStockMetabolicAge
    case miFitStockIdealWeight
    case miFitStockLeanBodyMass
    case miFitStockBodyType
    case miFitStockBodyScore
    case notImplemented

    var inputs: [EquationInput] {
        switch self {
        case .bodyMassIndex: [.weight, .height]
        case .wu2015FatFreeMass, .matias2021FatFreeMass, .wu2015FatMass, .wu2015FatPercentage, .wu2015FatFreeMassIndex, .wu2015FatMassIndex,
             .cunningham1980RestingEnergy, .miFitStockFatPercentage, .miFitStockWaterPercentage, .miFitStockBoneMass, .miFitStockMuscleMass,
             .miFitStockProteinPercentage, .miFitStockVisceralFat, .miFitStockMetabolicAge, .miFitStockLeanBodyMass, .miFitStockBodyType,
             .miFitStockBodyScore:
            [.weight, .height, .age, .sex, .impedance]
        case .miFitStockBasalMetabolism: [.weight, .height, .age, .sex]
        case .miFitStockIdealWeight: [.height, .sex]
        case .watson1980TotalBodyWater, .watson1980BodyWaterPercentage, .mifflinStJeor1990RestingEnergy: [.weight, .height, .age, .sex]
        case .janssen2000SkeletalMuscle: [.height, .age, .sex, .impedance]
        case .bodyMassIndex22ReferenceWeight: [.height]
        case .notImplemented: []
        }
    }

    var formula: String {
        switch self {
        case .bodyMassIndex: "W / H²"
        case .wu2015FatFreeMass: "FFM = 13.055 + 0.204 W + 0.394 H² / Z − 0.136 A + 8.125 S"
        case .matias2021FatFreeMass: "FFM = −2.261 + 0.327 H² / Z + 0.525 W + 5.462 S"
        case .wu2015FatMass: "FM = W − FFM"
        case .wu2015FatPercentage: "FM / W × 100, FM = W − FFM"
        case .watson1980TotalBodyWater: "M: 2.447 − 0.09516 A + 0.1074 H + 0.3362 W · F: −2.097 + 0.1069 H + 0.2466 W"
        case .watson1980BodyWaterPercentage: "TBW / W × 100"
        case .janssen2000SkeletalMuscle: "SMM = 0.401 H² / R + 3.825 S − 0.071 A + 5.102"
        case .mifflinStJeor1990RestingEnergy: "10 W + 6.25 H − 5 A + 5 (M) or − 161 (F)"
        case .bodyMassIndex22ReferenceWeight: "22 × H²"
        case .wu2015FatFreeMassIndex: "FFM / H²"
        case .wu2015FatMassIndex: "FM / H², FM = W − FFM"
        case .cunningham1980RestingEnergy: "BMR = 500 + 22 × LBM (kg)"
        case .miFitStockFatPercentage: "Fat % = (1 − (LBM − c) k / W) × 100"
        case .miFitStockWaterPercentage: "TBW % = 0.7 (100 − fat %) × k"
        case .miFitStockBoneMass: "Bone = −(b − 0.05158 LBM) ± 0.1"
        case .miFitStockMuscleMass: "Muscle = W − fat % W − bone"
        case .miFitStockProteinPercentage: "Protein % = muscle / W × 100 − water %"
        case .miFitStockVisceralFat: "Sex-specific weight, height and age polynomial"
        case .miFitStockBasalMetabolism: "Sex-specific linear in W, H, A"
        case .miFitStockMetabolicAge: "Sex-specific linear in H, W, A, Z"
        case .miFitStockIdealWeight: "M: 0.7 (H − 80) · F: 0.6 (H − 70)"
        case .miFitStockLeanBodyMass: "LBM = 0.09058 H² / 100 + 0.32 W + 12.226 − 0.0068 Z − 0.0542 A"
        case .miFitStockBodyType: "3 × fat tier + muscle tier + 1, nine classes"
        case .miFitStockBodyScore: "100 − sum of eight deductions"
        case .notImplemented: ""
        }
    }
}

public enum EquationInput: String, Hashable, Sendable {
    case weight
    case height
    case age
    case sex
    case impedance
}

public struct SignalRequirement: Hashable, Sendable {
    public let electrodePath: ElectrodePath?
    public let frequencyHertz: Double?
    public let minimumFrequencyCount: Int
    public let components: Set<ImpedanceComponent>

    public init(
        electrodePath: ElectrodePath? = nil,
        frequencyHertz: Double? = nil,
        minimumFrequencyCount: Int = 0,
        components: Set<ImpedanceComponent> = []
    ) {
        self.electrodePath = electrodePath
        self.frequencyHertz = frequencyHertz
        self.minimumFrequencyCount = minimumFrequencyCount
        self.components = components
    }

    public static let none = SignalRequirement()
}

public struct EquationEntry: Hashable, Sendable {
    public let model: ModelIdentity
    public let metric: Metric
    public let evidence: EvidenceStatus
    public let calculation: Calculation
    public let requirement: SignalRequirement
    public let population: String
    public let publishedError: String?
    public let citations: [Citation]
    public let source: ModelIdentity?
    public let assumptions: [String]

    public var inputs: [EquationInput] { calculation.inputs }
    public var formula: String { calculation.formula }

    public init(
        model: ModelIdentity,
        metric: Metric,
        evidence: EvidenceStatus,
        calculation: Calculation,
        requirement: SignalRequirement,
        population: String,
        publishedError: String? = nil,
        citations: [Citation],
        source: ModelIdentity? = nil,
        assumptions: [String] = []
    ) {
        self.model = model
        self.metric = metric
        self.evidence = evidence
        self.calculation = calculation
        self.requirement = requirement
        self.population = population
        self.publishedError = publishedError
        self.citations = citations
        self.source = source
        self.assumptions = assumptions
    }
}
