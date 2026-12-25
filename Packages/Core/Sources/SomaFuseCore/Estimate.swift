import Foundation

public struct ModelIdentity: Hashable, Sendable, Codable {
    public let identifier: Identifier
    public let version: Identifier

    public init(identifier: Identifier, version: Identifier) {
        self.identifier = identifier
        self.version = version
    }
}

public struct InputSnapshot: Hashable, Sendable {
    public let profile: Profile?
    public let observations: [Observation]
    public let capabilities: CapabilityDescriptor?

    public init(profile: Profile?, observations: [Observation], capabilities: CapabilityDescriptor?) {
        self.profile = profile
        self.observations = observations
        self.capabilities = capabilities
    }
}

public struct EstimateInputs: Hashable, Sendable, Codable {
    public let observationIDs: [UUID]
    public let profileRevision: ProfileRevisionID?
    public let capabilities: CapabilityDescriptor?

    public init(observationIDs: [UUID], profileRevision: ProfileRevisionID?, capabilities: CapabilityDescriptor?) throws {
        guard !observationIDs.isEmpty else { throw CoreError.missingInputs }
        guard Set(observationIDs).count == observationIDs.count else { throw CoreError.lineageMismatch }
        self.observationIDs = observationIDs.sorted { $0.uuidString < $1.uuidString }
        self.profileRevision = profileRevision
        self.capabilities = capabilities
    }

    public init(snapshot: InputSnapshot) throws {
        try self.init(
            observationIDs: snapshot.observations.map(\.id),
            profileRevision: snapshot.profile?.revision,
            capabilities: snapshot.capabilities
        )
    }

    public func verify(against snapshot: InputSnapshot) throws {
        let expected = try EstimateInputs(snapshot: snapshot)
        guard expected == self else { throw CoreError.lineageMismatch }
    }

    private enum CodingKeys: String, CodingKey { case observationIDs, profileRevision, capabilities }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            observationIDs: container.decode([UUID].self, forKey: .observationIDs),
            profileRevision: container.decodeIfPresent(ProfileRevisionID.self, forKey: .profileRevision),
            capabilities: container.decodeIfPresent(CapabilityDescriptor.self, forKey: .capabilities)
        )
    }
}

public enum Restriction: String, Hashable, Sendable, Codable {
    case missingProfile
    case invalidHeight
    case missingMeasurement
    case incompatibleTopology
    case incompatibleFrequency
    case unsupportedModel
}

public struct UnavailableReason: Hashable, Sendable, Codable {
    public let restrictions: Set<Restriction>
    public let qualityFlags: Set<Identifier>

    public init(restrictions: Set<Restriction>, qualityFlags: Set<Identifier> = []) throws {
        guard !restrictions.isEmpty else { throw CoreError.missingReason }
        self.restrictions = restrictions
        self.qualityFlags = qualityFlags
    }

    private enum CodingKeys: String, CodingKey { case restrictions, qualityFlags }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            restrictions: container.decode(Set<Restriction>.self, forKey: .restrictions),
            qualityFlags: container.decode(Set<Identifier>.self, forKey: .qualityFlags)
        )
    }
}

public enum EstimateOutcome: Hashable, Sendable, Codable {
    case available(Quantity)
    case unavailable(UnavailableReason)
}

public struct CalculationIdentity: Hashable, Sendable {
    public let sessionID: UUID
    public let model: ModelIdentity
    public let inputs: EstimateInputs
}

public struct Estimate: Hashable, Sendable, Codable {
    public let sessionID: UUID
    public let model: ModelIdentity
    public let metric: Metric
    public let inputs: EstimateInputs
    public let outcome: EstimateOutcome

    public var identity: CalculationIdentity {
        CalculationIdentity(sessionID: sessionID, model: model, inputs: inputs)
    }

    public init(
        sessionID: UUID,
        model: ModelIdentity,
        metric: Metric,
        inputs: EstimateInputs,
        outcome: EstimateOutcome
    ) throws {
        if case .available(let quantity) = outcome {
            try metric.accepts(quantity.unit)
            guard quantity.unit == metric.canonicalUnit else {
                throw CoreError.incompatibleUnit(metric: metric, unit: quantity.unit)
            }
        }
        self.sessionID = sessionID
        self.model = model
        self.metric = metric
        self.inputs = inputs
        self.outcome = outcome
    }

    private enum CodingKeys: String, CodingKey { case sessionID, model, metric, inputs, outcome }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            sessionID: container.decode(UUID.self, forKey: .sessionID),
            model: container.decode(ModelIdentity.self, forKey: .model),
            metric: container.decode(Metric.self, forKey: .metric),
            inputs: container.decode(EstimateInputs.self, forKey: .inputs),
            outcome: container.decode(EstimateOutcome.self, forKey: .outcome)
        )
    }
}
