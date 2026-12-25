import SomaFuseCore

public enum MiScaleCapabilities {
    public static let descriptor = try! CapabilityDescriptor(
        metrics: [
            MetricSupport(metric: .weight, units: [.kilogram, .pound, .jin]),
            MetricSupport(metric: .impedanceMagnitude, units: [.ohm])
        ],
        acquisitionMode: .known(.advertisement),
        electrodePath: .known(.footToFoot),
        frequencies: .unknown,
        impedanceComponents: .known([.magnitude])
    )
}
