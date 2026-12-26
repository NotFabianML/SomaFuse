import Foundation
import SomaFuseCore

public struct BodyMassIndexInputs: Hashable, Sendable {
    public let weightObservationID: UUID
    public let rawWeight: ObservationValue
    public let rawWeightUnit: MeasurementUnit
    public let weightKilograms: Scalar
    public let heightCentimeters: Scalar
    public let profileRevision: ProfileRevisionID
}

public struct EquationEvaluation: Hashable, Sendable {
    public let model: ModelIdentity
    public let citations: [Citation]
    public let outcome: EstimateOutcome
    public let estimate: Estimate?
    public let bodyMassIndexInputs: BodyMassIndexInputs?
    public let qualityFlags: Set<Identifier>
    public let assumptions: [String]

    init(
        model: ModelIdentity,
        citations: [Citation],
        outcome: EstimateOutcome,
        estimate: Estimate?,
        bodyMassIndexInputs: BodyMassIndexInputs?,
        qualityFlags: Set<Identifier> = [],
        assumptions: [String] = []
    ) {
        self.model = model
        self.citations = citations
        self.outcome = outcome
        self.estimate = estimate
        self.bodyMassIndexInputs = bodyMassIndexInputs
        self.qualityFlags = qualityFlags
        self.assumptions = assumptions
    }
}
