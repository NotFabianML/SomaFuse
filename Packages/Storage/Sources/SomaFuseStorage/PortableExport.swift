import Foundation
import SomaFuseCore

public enum ExportFormat: Hashable, Sendable {
    case json
    case csv

    var fileExtension: String {
        switch self {
        case .json: "json"
        case .csv: "csv"
        }
    }
}

public struct ExportSelection: Hashable, Sendable {
    public var includeEstimates: Bool

    public init(includeEstimates: Bool = false) {
        self.includeEstimates = includeEstimates
    }
}

public struct PortableDocument: Hashable, Sendable, Codable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let sessions: [Session]
    public let observations: [Observation]
    public let profileRevisions: [Profile]
    public let estimates: [Estimate]

    public init(
        sessions: [Session],
        observations: [Observation],
        profileRevisions: [Profile],
        estimates: [Estimate]
    ) throws {
        self.schemaVersion = Self.currentSchemaVersion
        self.sessions = sessions
        self.observations = observations
        self.profileRevisions = profileRevisions
        self.estimates = estimates
        try verifyIntegrity()
    }

    private enum CodingKeys: String, CodingKey { case schemaVersion, sessions, observations, profileRevisions, estimates }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        guard schemaVersion == Self.currentSchemaVersion else { throw StorageError.unsupportedExportVersion }
        sessions = try container.decode([Session].self, forKey: .sessions)
        observations = try container.decode([Observation].self, forKey: .observations)
        profileRevisions = try container.decode([Profile].self, forKey: .profileRevisions)
        estimates = try container.decode([Estimate].self, forKey: .estimates)
        try verifyIntegrity()
    }

    public static func decode(_ data: Data) throws -> PortableDocument {
        try JSONDecoder().decode(PortableDocument.self, from: data)
    }

    func verifyIntegrity() throws {
        let sessionIDs = Set(sessions.map(\.id))
        let observationIDs = Set(observations.map(\.id))
        let revisions = Set(profileRevisions.map(\.revision))
        guard observations.allSatisfy({ sessionIDs.contains($0.sessionID) }) else { throw StorageError.missingReference }
        for estimate in estimates {
            guard sessionIDs.contains(estimate.sessionID),
                  Set(estimate.inputs.observationIDs).isSubset(of: observationIDs),
                  estimate.inputs.profileRevision.map(revisions.contains) ?? true
            else { throw StorageError.missingReference }
        }
    }
}

enum PortableExport {
    static let csvHeader = "session_id,captured_at,metric,value,value_lower,value_upper,unit,origin,source,model_version,unavailable_reason"
    private static let formulaTriggers = Set("=+-@\t\r".unicodeScalars)

    static func document(sessions: [StoredSession], profiles: [Profile], selection: ExportSelection) throws -> PortableDocument {
        let estimates = selection.includeEstimates ? sessions.flatMap(\.estimates) : []
        let usedRevisions = Set(estimates.compactMap(\.inputs.profileRevision))
        return try PortableDocument(
            sessions: sessions.map(\.session),
            observations: sessions.flatMap(\.observations),
            profileRevisions: profiles.filter { usedRevisions.contains($0.revision) },
            estimates: estimates
        )
    }

    static func json(_ document: PortableDocument) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        return try encoder.encode(document)
    }

    static func csv(sessions: [StoredSession], selection: ExportSelection) -> Data {
        var lines = [csvHeader]
        for stored in sessions {
            let sessionID = stored.session.id.uuidString
            let capturedAt = timestamp(stored.session.time)
            for observation in stored.observations {
                let (value, lower, upper, reason) = valueColumns(observation.value)
                lines.append(row([
                    sessionID, capturedAt, observation.metric.rawValue, value, lower, upper, observation.unit.rawValue,
                    origin(observation.origin), observation.source.provider.rawValue, "", reason
                ]))
            }
            guard selection.includeEstimates else { continue }
            for estimate in stored.estimates {
                let (value, unit, reason) = outcomeColumns(estimate)
                lines.append(row([
                    sessionID, capturedAt, estimate.metric.rawValue, value, "", "", unit,
                    "estimated", "", "\(estimate.model.identifier.rawValue)@\(estimate.model.version.rawValue)", reason
                ]))
            }
        }
        return Data((lines.joined(separator: "\r\n") + "\r\n").utf8)
    }

    private static func row(_ columns: [String]) -> String {
        let protected = columns.enumerated().map { index, text in
            (3...5).contains(index) ? quoted(text) : quoted(protectedFromFormula(text))
        }
        return protected.joined(separator: ",")
    }

    static func protectedFromFormula(_ text: String) -> String {
        guard let first = text.unicodeScalars.first, formulaTriggers.contains(first) else { return text }
        return "'" + text
    }

    static func quoted(_ text: String) -> String {
        guard text.contains(where: { $0 == "," || $0 == "\"" || $0 == "\r" || $0 == "\n" || $0 == "\r\n" }) else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func timestamp(_ time: CaptureTime) -> String {
        let style = Date.ISO8601FormatStyle(
            dateSeparator: .dash,
            dateTimeSeparator: .standard,
            timeSeparator: .colon,
            timeZoneSeparator: .colon,
            timeZone: TimeZone(secondsFromGMT: time.utcOffsetSeconds) ?? .gmt
        )
        return time.instant.formatted(style)
    }

    private static func origin(_ origin: Origin) -> String {
        switch origin {
        case .measured: "measured"
        case .manual: "manual"
        case .imported(let status): "imported_\(status.rawValue)"
        }
    }

    private static func valueColumns(_ value: ObservationValue) -> (String, String, String, String) {
        switch value {
        case .scalar(let scalar): (String(scalar.value), "", "", "")
        case .interval(let interval): ("", String(interval.lower.value), String(interval.upper.value), "interval")
        case .missing(let reason): ("", "", "", reason.rawValue)
        }
    }

    private static func outcomeColumns(_ estimate: Estimate) -> (String, String, String) {
        switch estimate.outcome {
        case .available(let quantity):
            (String(quantity.value.value), quantity.unit.rawValue, "")
        case .unavailable(let reason):
            ("", estimate.metric.canonicalUnit.rawValue, reason.restrictions.map(\.rawValue).sorted().joined(separator: ";"))
        }
    }
}
