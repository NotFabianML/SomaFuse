import Foundation
import SomaFuseCore

public enum WeightExportSetting: String, Hashable, Sendable, Codable {
    case off
    case on

    public static let `default`: WeightExportSetting = .off
}

public enum WeightExportRejection: Error, Hashable, Sendable {
    case exportDisabled
    case notConfirmed
    case notMeasured
    case notWeight
    case missingValue
    case interval
}

public struct WeightWrite: Hashable, Sendable, Codable {
    public let sessionID: UUID
    public let observationID: UUID
    public let kilograms: Double
    public let capturedAt: Date
    public let syncIdentifier: String
    public let syncVersion: Int
}

public enum WeightExportMetadata {
    public static let syncIdentifierKey = "HKMetadataKeySyncIdentifier"
    public static let syncIdentifierPrefix = "somafuse.weight."

    public static func isSomaFuse(syncIdentifier: String?) -> Bool {
        syncIdentifier?.hasPrefix(syncIdentifierPrefix) == true
    }
}

public enum WeightExportPolicy {
    public static func plan(
        setting: WeightExportSetting,
        session: Session,
        observations: [Observation]
    ) -> Result<WeightWrite, WeightExportRejection> {
        guard setting == .on else { return .failure(.exportDisabled) }
        guard session.state == .confirmed else { return .failure(.notConfirmed) }
        guard let observation = observations.first(where: { $0.sessionID == session.id && $0.metric == .weight }) else {
            return .failure(.notWeight)
        }
        guard observation.origin == .measured else { return .failure(.notMeasured) }
        switch observation.value {
        case .missing:
            return .failure(.missingValue)
        case .interval:
            return .failure(.interval)
        case .scalar(let scalar):
            return .success(
                WeightWrite(
                    sessionID: session.id,
                    observationID: observation.id,
                    kilograms: scalar.value,
                    capturedAt: session.time.instant,
                    syncIdentifier: "\(WeightExportMetadata.syncIdentifierPrefix)\(session.id.uuidString).\(observation.id.uuidString)",
                    syncVersion: 1
                )
            )
        }
    }
}
