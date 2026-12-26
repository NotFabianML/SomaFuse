import Foundation

public enum Known<Value: Hashable & Sendable & Codable>: Hashable, Sendable, Codable {
    case known(Value)
    case unknown
}

public enum AcquisitionMode: String, Hashable, Sendable, Codable {
    case liveStream
    case advertisement
    case importedHistory
    case manualEntry
}

public enum ElectrodePath: String, Hashable, Sendable, Codable {
    case footToFoot
    case handToHand
    case handToFoot
    case segmental
}

public enum ImpedanceComponent: String, Hashable, Sendable, Codable {
    case magnitude
    case resistance
    case reactance
    case phase
}

public struct Frequencies: Hashable, Sendable, Codable {
    public let hertz: [Double]

    public init(_ hertz: [Double]) throws {
        guard !hertz.isEmpty, hertz.allSatisfy({ $0.isFinite && $0 > 0 }), Set(hertz).count == hertz.count else {
            throw CoreError.invalidFrequencies
        }
        self.hertz = hertz.sorted()
    }

    public init(from decoder: any Decoder) throws {
        try self.init(decoder.singleValueContainer().decode([Double].self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(hertz)
    }
}

public struct MetricSupport: Hashable, Sendable, Codable {
    public let metric: Metric
    public let units: Set<MeasurementUnit>

    public init(metric: Metric, units: Set<MeasurementUnit>) throws {
        guard !units.isEmpty else { throw CoreError.emptyUnits }
        try units.forEach(metric.accepts)
        self.metric = metric
        self.units = units
    }

    private enum CodingKeys: String, CodingKey { case metric, units }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(metric: container.decode(Metric.self, forKey: .metric), units: container.decode(Set<MeasurementUnit>.self, forKey: .units))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(metric, forKey: .metric)
        try container.encode(units.sorted { $0.rawValue < $1.rawValue }, forKey: .units)
    }
}

public struct CapabilityDescriptor: Hashable, Sendable, Codable {
    public let metrics: [MetricSupport]
    public let acquisitionMode: Known<AcquisitionMode>
    public let electrodePath: Known<ElectrodePath>
    public let frequencies: Known<Frequencies>
    public let impedanceComponents: Known<Set<ImpedanceComponent>>

    public init(
        metrics: [MetricSupport],
        acquisitionMode: Known<AcquisitionMode>,
        electrodePath: Known<ElectrodePath>,
        frequencies: Known<Frequencies>,
        impedanceComponents: Known<Set<ImpedanceComponent>>
    ) throws {
        var seen = Set<Metric>()
        for support in metrics where !seen.insert(support.metric).inserted {
            throw CoreError.duplicateMetric(support.metric)
        }
        self.metrics = metrics.sorted { $0.metric.rawValue < $1.metric.rawValue }
        self.acquisitionMode = acquisitionMode
        self.electrodePath = electrodePath
        self.frequencies = frequencies
        self.impedanceComponents = impedanceComponents
    }

    private enum CodingKeys: String, CodingKey {
        case metrics, acquisitionMode, electrodePath, frequencies, impedanceComponents
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            metrics: container.decode([MetricSupport].self, forKey: .metrics),
            acquisitionMode: container.decode(Known<AcquisitionMode>.self, forKey: .acquisitionMode),
            electrodePath: container.decode(Known<ElectrodePath>.self, forKey: .electrodePath),
            frequencies: container.decode(Known<Frequencies>.self, forKey: .frequencies),
            impedanceComponents: container.decode(Known<Set<ImpedanceComponent>>.self, forKey: .impedanceComponents)
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(metrics, forKey: .metrics)
        try container.encode(acquisitionMode, forKey: .acquisitionMode)
        try container.encode(electrodePath, forKey: .electrodePath)
        try container.encode(frequencies, forKey: .frequencies)
        try container.encode(impedanceComponents.canonicalPayload, forKey: .impedanceComponents)
    }
}

private extension Known where Value == Set<ImpedanceComponent> {
    var canonicalPayload: Known<[ImpedanceComponent]> {
        switch self {
        case .known(let components): .known(components.sorted { $0.rawValue < $1.rawValue })
        case .unknown: .unknown
        }
    }
}
