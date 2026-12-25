import SomaFuseCore
import SomaFuseWeightExport

extension HealthConnection {
    func exportConfirmed(session: Session, observations: [Observation]) async {
        let setting: WeightExportSetting = exportEnabled ? .on : .off
        _ = await queue.submit(setting: setting, session: session, observations: observations)
    }
}
