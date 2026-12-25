import SomaFuseCore
import SomaFuseXiaomi

extension InputSnapshot {
    init(profile: Profile?, observations: [Observation]) {
        let fromScale = observations.contains { $0.source.provider.rawValue == MiScaleCapabilities.provider }
        self.init(profile: profile, observations: observations, capabilities: fromScale ? MiScaleCapabilities.descriptor : nil)
    }
}
