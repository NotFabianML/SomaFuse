import Foundation

public enum Metric: String, Hashable, Sendable, Codable {
    case weight
    case bodyMassIndex
    case bodyFatPercentage
    case fatFreeMass
    case fatMass
    case totalBodyWater
    case bodyWaterPercentage
    case muscleMass
    case skeletalMuscleMass
    case restingEnergy
    case referenceWeight
    case impedanceMagnitude
    case resistance
    case reactance
    case phaseAngle
    case boneMass
    case leanBodyMass
    case proteinPercentage
    case visceralFatLevel
    case metabolicAge
    case bodyType
    case bodyScore
    case fatFreeMassIndex
    case fatMassIndex

    public var dimension: MeasurementDimension {
        switch self {
        case .weight, .fatFreeMass, .fatMass, .totalBodyWater, .muscleMass, .skeletalMuscleMass, .referenceWeight, .boneMass, .leanBodyMass: .mass
        case .bodyMassIndex, .fatFreeMassIndex, .fatMassIndex: .bodyMassIndex
        case .bodyFatPercentage, .bodyWaterPercentage, .proteinPercentage: .ratio
        case .restingEnergy: .energyRate
        case .impedanceMagnitude, .resistance, .reactance: .resistance
        case .phaseAngle: .angle
        case .visceralFatLevel, .bodyType: .level
        case .metabolicAge: .age
        case .bodyScore: .score
        }
    }

    public var canonicalUnit: MeasurementUnit {
        switch dimension {
        case .mass: .kilogram
        case .bodyMassIndex: .kilogramPerSquareMeter
        case .ratio: .percent
        case .resistance: .ohm
        case .angle: .degree
        case .energyRate: .kilocaloriePerDay
        case .level: .level
        case .age: .year
        case .score: .point
        }
    }

    func accepts(_ unit: MeasurementUnit) throws {
        guard unit.dimension == dimension else { throw CoreError.incompatibleUnit(metric: self, unit: unit) }
    }
}

public enum UpstreamStatus: String, Hashable, Sendable, Codable {
    case measured
    case estimated
    case unknown
}

public enum Origin: Hashable, Sendable, Codable {
    case measured
    case manual
    case imported(UpstreamStatus)
}

public struct Source: Hashable, Sendable, Codable {
    public let provider: Identifier
    public let key: Identifier
    public let acquiredAt: Date
    public let sampleID: Identifier?

    public init(provider: Identifier, key: Identifier, acquiredAt: Date, sampleID: Identifier?) {
        self.provider = provider
        self.key = key
        self.acquiredAt = acquiredAt
        self.sampleID = sampleID
    }
}

public struct Observation: Hashable, Sendable, Codable, Identifiable {
    public let id: UUID
    public let sessionID: UUID
    public let metric: Metric
    public let origin: Origin
    public let input: ObservationValue
    public let inputUnit: MeasurementUnit
    public let source: Source
    public let value: ObservationValue

    public var unit: MeasurementUnit { metric.canonicalUnit }

    public init(
        id: UUID,
        sessionID: UUID,
        metric: Metric,
        origin: Origin,
        input: ObservationValue,
        inputUnit: MeasurementUnit,
        source: Source
    ) throws {
        try metric.accepts(inputUnit)
        self.id = id
        self.sessionID = sessionID
        self.metric = metric
        self.origin = origin
        self.input = input
        self.inputUnit = inputUnit
        self.source = source
        self.value = try input.scaled(by: inputUnit.factorToCanonical)
    }

    private enum CodingKeys: String, CodingKey { case id, sessionID, metric, origin, input, inputUnit, source }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: container.decode(UUID.self, forKey: .id),
            sessionID: container.decode(UUID.self, forKey: .sessionID),
            metric: container.decode(Metric.self, forKey: .metric),
            origin: container.decode(Origin.self, forKey: .origin),
            input: container.decode(ObservationValue.self, forKey: .input),
            inputUnit: container.decode(MeasurementUnit.self, forKey: .inputUnit),
            source: container.decode(Source.self, forKey: .source)
        )
    }
}
