import SomaFuseCore

public struct ColeParameters: Hashable, Sendable {
    public let zeroFrequencyResistanceOhms: Double
    public let infiniteFrequencyResistanceOhms: Double
    public let relaxationSeconds: Double
    public let alpha: Double

    public init(
        zeroFrequencyResistanceOhms: Double,
        infiniteFrequencyResistanceOhms: Double,
        relaxationSeconds: Double,
        alpha: Double
    ) {
        self.zeroFrequencyResistanceOhms = zeroFrequencyResistanceOhms
        self.infiniteFrequencyResistanceOhms = infiniteFrequencyResistanceOhms
        self.relaxationSeconds = relaxationSeconds
        self.alpha = alpha
    }

    public var characteristicFrequencyHertz: Double { 1 / (2 * Double.pi * relaxationSeconds) }
}

public struct SpectrumFit: Hashable, Sendable {
    public let modelID: Identifier
    public let modelVersion: Int
    public let parameters: ColeParameters
    public let residualRMSOhms: Double
    public let relativeResidual: Double
    public let frequencyCount: Int
}
