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
}

public enum Calculation: String, Hashable, Sendable {
    case bodyMassIndex
    case wu2015FatFreeMass
    case notImplemented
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
    public let citations: [Citation]

    public init(
        model: ModelIdentity,
        metric: Metric,
        evidence: EvidenceStatus,
        calculation: Calculation,
        requirement: SignalRequirement,
        population: String,
        citations: [Citation]
    ) {
        self.model = model
        self.metric = metric
        self.evidence = evidence
        self.calculation = calculation
        self.requirement = requirement
        self.population = population
        self.citations = citations
    }
}
