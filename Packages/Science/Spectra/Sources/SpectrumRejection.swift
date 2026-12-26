public enum SpectrumRejection: Error, Hashable, Sendable {
    case singleFrequency
    case insufficientFrequencies(distinct: Int, required: Int)
    case missingPhase
    case nonFinite
    case nonConvergence
    case nonPhysical
    case poorFit(relativeResidual: Double, limit: Double)
}
