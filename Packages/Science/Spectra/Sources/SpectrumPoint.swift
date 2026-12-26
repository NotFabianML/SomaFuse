import Foundation

public struct SpectrumPoint: Hashable, Sendable {
    public let frequencyHertz: Double
    public let resistanceOhms: Double
    public let reactanceOhms: Double?

    public init(frequencyHertz: Double, resistanceOhms: Double, reactanceOhms: Double?) {
        self.frequencyHertz = frequencyHertz
        self.resistanceOhms = resistanceOhms
        self.reactanceOhms = reactanceOhms
    }
}
