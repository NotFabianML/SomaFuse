import Foundation
import SomaFuseCore
import SomaFuseScience
import SomaFuseStorage
import SomaFuseTrends

struct CompositionEstimate: Hashable {
    static let metrics: Set<Metric> = [.bodyFatPercentage, .muscleMass, .bodyWaterPercentage, .restingEnergy]

    let sessionID: UUID
    let date: Date
    let value: Double
    let unit: MeasurementUnit
    let metric: Metric
    let model: ModelIdentity
    let isStock: Bool

    static func estimates(in stored: StoredSession) -> [CompositionEstimate] {
        stored.estimates.compactMap { estimate in
            guard metrics.contains(estimate.metric), case .available(let quantity) = estimate.outcome else { return nil }
            return CompositionEstimate(
                sessionID: stored.session.id,
                date: stored.session.time.instant,
                value: quantity.value.value,
                unit: quantity.unit,
                metric: estimate.metric,
                model: estimate.model,
                isStock: EquationRegistry.v1.entry(for: estimate.model)?.evidence == .stockCompatible
            )
        }
    }

    var seriesName: String {
        isStock ? String(localized: "From your scale's app") : model.shortName
    }

    var modelEstimate: ModelEstimate {
        ModelEstimate(date: date, value: value, modelIdentifier: model.identifier.rawValue, modelVersion: model.version.rawValue)
    }
}
