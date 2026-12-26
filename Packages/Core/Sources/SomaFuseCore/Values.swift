import Foundation

public enum CoreError: Error, Hashable, Sendable {
    case emptyIdentifier
    case nonFiniteValue
    case unorderedInterval
    case incompatibleUnit(metric: Metric, unit: MeasurementUnit)
    case nonPositiveHeight
    case invalidBirthDate
    case invalidUtcOffset
    case missingInputs
    case missingReason
    case lineageMismatch
    case invalidFrequencies
    case duplicateMetric(Metric)
    case emptyUnits
}

public struct Identifier: Hashable, Sendable, Codable, CustomStringConvertible {
    public let rawValue: String

    public init(_ rawValue: String) throws {
        guard !rawValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw CoreError.emptyIdentifier }
        self.rawValue = rawValue
    }

    public init(from decoder: any Decoder) throws {
        try self.init(decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public var description: String { rawValue }
}

public struct Scalar: Hashable, Sendable, Codable {
    public let value: Double

    public init(_ value: Double) throws {
        guard value.isFinite else { throw CoreError.nonFiniteValue }
        self.value = value
    }

    public init(from decoder: any Decoder) throws {
        try self.init(decoder.singleValueContainer().decode(Double.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

public struct Interval: Hashable, Sendable, Codable {
    public let lower: Scalar
    public let upper: Scalar

    public init(lower: Scalar, upper: Scalar) throws {
        guard lower.value <= upper.value else { throw CoreError.unorderedInterval }
        self.lower = lower
        self.upper = upper
    }

    private enum CodingKeys: String, CodingKey { case lower, upper }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(lower: container.decode(Scalar.self, forKey: .lower), upper: container.decode(Scalar.self, forKey: .upper))
    }
}

public enum MeasurementDimension: String, Hashable, Sendable, Codable {
    case mass
    case resistance
    case angle
    case ratio
    case bodyMassIndex
    case energyRate
    case level
    case age
    case score
}

public enum MeasurementUnit: String, Hashable, Sendable, Codable {
    case kilogram
    case pound
    case jin
    case ohm
    case degree
    case percent
    case kilogramPerSquareMeter
    case kilocaloriePerDay
    case level
    case year
    case point

    public var dimension: MeasurementDimension {
        switch self {
        case .kilogram, .pound, .jin: .mass
        case .ohm: .resistance
        case .degree: .angle
        case .percent: .ratio
        case .kilogramPerSquareMeter: .bodyMassIndex
        case .kilocaloriePerDay: .energyRate
        case .level: .level
        case .year: .age
        case .point: .score
        }
    }

    public static let kilogramsPerPound = 0.45359237
    public static let kilogramsPerJin = 0.5

    var factorToCanonical: Double {
        switch self {
        case .pound: Self.kilogramsPerPound
        case .jin: Self.kilogramsPerJin
        default: 1
        }
    }
}

public struct Quantity: Hashable, Sendable, Codable {
    public let value: Scalar
    public let unit: MeasurementUnit

    public init(value: Scalar, unit: MeasurementUnit) {
        self.value = value
        self.unit = unit
    }
}

public enum MissingReason: String, Hashable, Sendable, Codable {
    case notReported
    case notMeasured
    case unsupportedByDevice
    case userDeclined
    case invalidReading
}

public enum ObservationValue: Hashable, Sendable, Codable {
    case scalar(Scalar)
    case interval(Interval)
    case missing(MissingReason)

    func scaled(by factor: Double) throws -> ObservationValue {
        switch self {
        case .scalar(let scalar):
            .scalar(try Scalar(scalar.value * factor))
        case .interval(let interval):
            .interval(try Interval(lower: Scalar(interval.lower.value * factor), upper: Scalar(interval.upper.value * factor)))
        case .missing:
            self
        }
    }
}
