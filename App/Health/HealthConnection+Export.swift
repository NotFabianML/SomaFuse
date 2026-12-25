import SomaFuseCore
import SomaFuseWeightExport

extension HealthConnection {
    func exportConfirmed(session: Session, observations: [Observation]) async {
        let setting: WeightExportSetting = exportEnabled ? .on : .off
        let canWrite = exportConsent
        let outcome = await queue.submit(
            setting: setting, session: session, observations: observations, canWrite: canWrite
        )
        guard canWrite() else { return }
        switch outcome {
        case .pending: exportProblem = .writeFailed
        case .written, .alreadyWritten: exportProblem = nil
        case .rejected: break
        }
    }
}
