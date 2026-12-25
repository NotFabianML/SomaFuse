import SomaFuseCore
import SomaFuseWeightExport

extension HealthConnection {
    func exportConfirmed(session: Session, observations: [Observation]) async {
        let setting: WeightExportSetting = exportEnabled ? .on : .off
        switch await queue.submit(setting: setting, session: session, observations: observations) {
        case .pending: exportProblem = .writeFailed
        case .written, .alreadyWritten: exportProblem = nil
        case .rejected: break
        }
    }
}
