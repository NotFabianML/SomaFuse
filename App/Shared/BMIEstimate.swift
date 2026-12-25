import Foundation
import SomaFuseCore
import SomaFuseStorage
import SomaFuseTrends

struct BMIEstimate: Hashable {
    let date: Date
    let value: Double
    let modelIdentifier: String
    let modelVersion: String

    static func estimates(in stored: StoredSession) -> [BMIEstimate] {
        stored.estimates.compactMap { estimate in
            guard estimate.metric == .bodyMassIndex, case .available(let quantity) = estimate.outcome else { return nil }
            return BMIEstimate(
                date: stored.session.time.instant,
                value: quantity.value.value,
                modelIdentifier: estimate.model.identifier.rawValue,
                modelVersion: estimate.model.version.rawValue
            )
        }
    }

    var modelEstimate: ModelEstimate {
        ModelEstimate(date: date, value: value, modelIdentifier: modelIdentifier, modelVersion: Int(modelVersion) ?? 0)
    }
}
