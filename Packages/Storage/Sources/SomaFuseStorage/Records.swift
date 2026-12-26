import Foundation
import GRDB
import SomaFuseCore

func args(_ values: (any DatabaseValueConvertible)?...) -> StatementArguments {
    StatementArguments(values)
}

enum Records {
    private static func encoded<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let text = String(data: try encoder.encode(value), encoding: .utf8) else { throw StorageError.corruptRecord }
        return text
    }

    private static func decoded<T: Decodable>(_ type: T.Type, from text: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(text.utf8))
    }

    private static func uuid(_ text: String) throws -> UUID {
        guard let value = UUID(uuidString: text) else { throw StorageError.corruptRecord }
        return value
    }

    private static func sex(_ text: String) throws -> BiologicalSex {
        guard let value = BiologicalSex(rawValue: text) else { throw StorageError.corruptRecord }
        return value
    }

    private static func corrupt<T>(_ body: () throws -> T) throws -> T {
        do {
            return try body()
        } catch {
            throw StorageError.corruptRecord
        }
    }

    static func insert(_ profile: Profile, _ db: Database) throws {
        let key = profile.revision.rawValue.uuidString
        if let stored = try Self.profile(db, revision: profile.revision) {
            guard stored == profile else { throw StorageError.conflict }
        } else {
            try db.execute(
                sql: "INSERT INTO profile_revision (id, created_at, height_centimeters, birth_date, sex) VALUES (?, ?, ?, ?, ?)",
                arguments: args(
                    key,
                    profile.createdAt.timeIntervalSinceReferenceDate,
                    profile.inputs.heightCentimeters,
                    profile.inputs.birthDate?.timeIntervalSinceReferenceDate,
                    profile.inputs.sex?.rawValue
                )
            )
        }
        try db.execute(
            sql: "INSERT INTO active_profile (slot, revision_id) VALUES (1, ?) ON CONFLICT (slot) DO UPDATE SET revision_id = excluded.revision_id",
            arguments: [key]
        )
    }

    static func profile(_ db: Database, revision: ProfileRevisionID) throws -> Profile? {
        try Row.fetchOne(
            db,
            sql: "SELECT * FROM profile_revision WHERE id = ?",
            arguments: [revision.rawValue.uuidString]
        ).map(profile)
    }

    static func activeProfile(_ db: Database) throws -> Profile? {
        try Row.fetchOne(
            db,
            sql: "SELECT p.* FROM profile_revision p JOIN active_profile a ON a.revision_id = p.id WHERE a.slot = 1"
        ).map(profile)
    }

    private static func profile(_ row: Row) throws -> Profile {
        try corrupt {
            Profile(
                revision: ProfileRevisionID(try uuid(try row.decode(forColumn: "id"))),
                createdAt: Date(timeIntervalSinceReferenceDate: try row.decode(forColumn: "created_at")),
                inputs: try ProfileInputs(
                    heightCentimeters: try row.decode(forColumn: "height_centimeters"),
                    birthDate: (try row.decode(forColumn: "birth_date") as Double?).map(Date.init(timeIntervalSinceReferenceDate:)),
                    sex: (try row.decode(forColumn: "sex") as String?).map(sex)
                )
            )
        }
    }

    static func insert(_ session: Session, observations: [Observation], _ db: Database) throws -> SaveOutcome {
        if try Row.fetchOne(db, sql: "SELECT 1 FROM session WHERE id = ?", arguments: [session.id.uuidString]) != nil {
            guard let stored = try stored(db, sessionID: session.id),
                  stored.session == session,
                  Set(stored.observations) == Set(observations)
            else { throw StorageError.conflict }
            return .alreadyStored
        }
        let clock = session.time.deviceClock
        try db.execute(
            sql: """
            INSERT INTO session (id, captured_at, utc_offset_seconds, device_clock_instant, device_clock_status, state)
            VALUES (?, ?, ?, ?, ?, 'confirmed')
            """,
            arguments: args(
                session.id.uuidString,
                session.time.instant.timeIntervalSinceReferenceDate,
                session.time.utcOffsetSeconds,
                clock?.instant.timeIntervalSinceReferenceDate,
                clock?.status.rawValue
            )
        )
        for observation in observations { try insert(observation, db) }
        return .inserted
    }

    private static func insert(_ observation: Observation, _ db: Database) throws {
        let id = observation.id.uuidString
        let source = observation.source
        if try Row.fetchOne(db, sql: "SELECT 1 FROM observation WHERE id = ?", arguments: [id]) != nil {
            throw StorageError.conflict
        }
        if let sample = source.sampleID,
           try Row.fetchOne(
               db,
               sql: "SELECT 1 FROM observation WHERE source_provider = ? AND source_key = ? AND source_sample_id = ?",
               arguments: [source.provider.rawValue, source.key.rawValue, sample.rawValue]
           ) != nil {
            throw StorageError.duplicateSourceSample
        }
        let origin: (String, String?)
        switch observation.origin {
        case .measured: origin = ("measured", nil)
        case .manual: origin = ("manual", nil)
        case .imported(let status): origin = ("imported", status.rawValue)
        }
        var scalar: Double?
        var lower: Double?
        var upper: Double?
        var missing: String?
        let kind: String
        switch observation.input {
        case .scalar(let value): kind = "scalar"; scalar = value.value
        case .interval(let value): kind = "interval"; lower = value.lower.value; upper = value.upper.value
        case .missing(let reason): kind = "missing"; missing = reason.rawValue
        }
        try db.execute(
            sql: """
            INSERT INTO observation (
                id, session_id, metric, origin, upstream_status, input_kind, input_scalar, input_lower, input_upper,
                input_missing_reason, input_unit, source_provider, source_key, source_acquired_at, source_sample_id
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            arguments: args(
                id, observation.sessionID.uuidString, observation.metric.rawValue, origin.0, origin.1, kind,
                scalar, lower, upper, missing, observation.inputUnit.rawValue,
                source.provider.rawValue, source.key.rawValue, source.acquiredAt.timeIntervalSinceReferenceDate, source.sampleID?.rawValue
            )
        )
    }

    static func insert(_ estimate: Estimate, _ db: Database) throws {
        let sessionKey = estimate.sessionID.uuidString
        guard try Row.fetchOne(db, sql: "SELECT 1 FROM session WHERE id = ?", arguments: [sessionKey]) != nil else {
            throw StorageError.missingReference
        }
        let lineage = try encoded(estimate.inputs)
        let existing = try Row.fetchOne(
            db,
            sql: """
            SELECT * FROM estimate
            WHERE session_id = ? AND model_identifier = ? AND model_version = ? AND metric = ? AND lineage_key = ?
            """,
            arguments: [sessionKey, estimate.model.identifier.rawValue, estimate.model.version.rawValue, estimate.metric.rawValue, lineage]
        )
        if let existing {
            guard try self.estimate(existing, db) == estimate else { throw StorageError.conflict }
            return
        }
        var value: Double?
        var unit: String?
        var restrictions: String?
        var flags: String?
        switch estimate.outcome {
        case .available(let quantity):
            value = quantity.value.value
            unit = quantity.unit.rawValue
        case .unavailable(let reason):
            restrictions = try encoded(reason.restrictions.map(\.rawValue).sorted())
            flags = try encoded(reason.qualityFlags.map(\.rawValue).sorted())
        }
        try db.execute(
            sql: """
            INSERT INTO estimate (
                session_id, model_identifier, model_version, metric, profile_revision_id, capabilities_json, lineage_key,
                result_value, result_unit, unavailable_restrictions, unavailable_quality_flags, assumptions_json
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            arguments: args(
                sessionKey, estimate.model.identifier.rawValue, estimate.model.version.rawValue, estimate.metric.rawValue,
                estimate.inputs.profileRevision?.rawValue.uuidString,
                try estimate.inputs.capabilities.map { try encoded($0) },
                lineage, value, unit, restrictions, flags,
                try estimate.assumptions.map { try encoded($0) }
            )
        )
        let estimateID = db.lastInsertedRowID
        for observation in estimate.inputs.observationIDs {
            try db.execute(
                sql: "INSERT INTO estimate_input (estimate_id, observation_id, session_id) VALUES (?, ?, ?)",
                arguments: [estimateID, observation.uuidString, sessionKey]
            )
        }
    }

    static func stored(_ db: Database, sessionID: UUID) throws -> StoredSession? {
        guard let row = try Row.fetchOne(db, sql: "SELECT * FROM session WHERE id = ?", arguments: [sessionID.uuidString]) else {
            return nil
        }
        let session = try corrupt {
            let clockInstant: Double? = try row.decode(forColumn: "device_clock_instant")
            let clockStatus: String? = try row.decode(forColumn: "device_clock_status")
            let clock: DeviceClock? = try clockInstant.map { instant in
                guard let status = clockStatus.flatMap(DeviceClock.Status.init(rawValue:)) else { throw StorageError.corruptRecord }
                return DeviceClock(instant: Date(timeIntervalSinceReferenceDate: instant), status: status)
            }
            return Session(
                id: try uuid(try row.decode(forColumn: "id")),
                time: try CaptureTime(
                    instant: Date(timeIntervalSinceReferenceDate: try row.decode(forColumn: "captured_at")),
                    utcOffsetSeconds: try row.decode(forColumn: "utc_offset_seconds"),
                    deviceClock: clock
                ),
                state: .confirmed
            )
        }
        let observations = try Row.fetchAll(
            db,
            sql: "SELECT * FROM observation WHERE session_id = ? ORDER BY source_acquired_at, id",
            arguments: [sessionID.uuidString]
        ).map(observation)
        let estimates = try Row.fetchAll(
            db,
            sql: "SELECT * FROM estimate WHERE session_id = ? ORDER BY id",
            arguments: [sessionID.uuidString]
        ).map { try estimate($0, db) }
        return StoredSession(session: session, observations: observations, estimates: estimates)
    }

    private static func observation(_ row: Row) throws -> Observation {
        try corrupt {
            func required<T: DatabaseValueConvertible>(_ column: String) throws -> T { try row.decode(forColumn: column) }
            let kind: String = try required("input_kind")
            let input: ObservationValue
            switch kind {
            case "scalar":
                input = .scalar(try Scalar(try required("input_scalar")))
            case "interval":
                input = .interval(try Interval(lower: Scalar(try required("input_lower")), upper: Scalar(try required("input_upper"))))
            case "missing":
                guard let reason = MissingReason(rawValue: try required("input_missing_reason")) else { throw StorageError.corruptRecord }
                input = .missing(reason)
            default:
                throw StorageError.corruptRecord
            }
            let origin: Origin
            switch try required("origin") as String {
            case "measured": origin = .measured
            case "manual": origin = .manual
            case "imported":
                guard let status = UpstreamStatus(rawValue: try required("upstream_status")) else { throw StorageError.corruptRecord }
                origin = .imported(status)
            default: throw StorageError.corruptRecord
            }
            guard let metric = Metric(rawValue: try required("metric")), let unit = MeasurementUnit(rawValue: try required("input_unit")) else {
                throw StorageError.corruptRecord
            }
            let sample: String? = try required("source_sample_id")
            return try Observation(
                id: try uuid(try required("id")),
                sessionID: try uuid(try required("session_id")),
                metric: metric,
                origin: origin,
                input: input,
                inputUnit: unit,
                source: Source(
                    provider: Identifier(try required("source_provider")),
                    key: Identifier(try required("source_key")),
                    acquiredAt: Date(timeIntervalSinceReferenceDate: try required("source_acquired_at")),
                    sampleID: try sample.map { try Identifier($0) }
                )
            )
        }
    }

    private static func estimate(_ row: Row, _ db: Database) throws -> Estimate {
        let observationIDs = try String.fetchAll(
            db,
            sql: "SELECT observation_id FROM estimate_input WHERE estimate_id = ? ORDER BY observation_id",
            arguments: [row.decode(Int64.self, forColumn: "id")]
        )
        return try corrupt {
            func required<T: DatabaseValueConvertible>(_ column: String) throws -> T { try row.decode(forColumn: column) }
            let profile: String? = try required("profile_revision_id")
            let capabilities: String? = try required("capabilities_json")
            let inputs = try EstimateInputs(
                observationIDs: try observationIDs.map(uuid),
                profileRevision: try profile.map { ProfileRevisionID(try uuid($0)) },
                capabilities: try capabilities.map { try decoded(CapabilityDescriptor.self, from: $0) }
            )
            guard let metric = Metric(rawValue: try required("metric")) else { throw StorageError.corruptRecord }
            let value: Double? = try required("result_value")
            let outcome: EstimateOutcome
            if let value {
                guard let unit = MeasurementUnit(rawValue: try required("result_unit")) else { throw StorageError.corruptRecord }
                outcome = .available(Quantity(value: try Scalar(value), unit: unit))
            } else {
                let restrictions = try decoded([String].self, from: try required("unavailable_restrictions"))
                let flags = try decoded([String].self, from: try required("unavailable_quality_flags"))
                outcome = .unavailable(try UnavailableReason(
                    restrictions: Set(try restrictions.map { raw -> Restriction in
                        guard let item = Restriction(rawValue: raw) else { throw StorageError.corruptRecord }
                        return item
                    }),
                    qualityFlags: Set(try flags.map { try Identifier($0) })
                ))
            }
            let assumptions: String? = try required("assumptions_json")
            return try Estimate(
                sessionID: try uuid(try required("session_id")),
                model: ModelIdentity(identifier: Identifier(try required("model_identifier")), version: Identifier(try required("model_version"))),
                metric: metric,
                inputs: inputs,
                outcome: outcome,
                assumptions: try assumptions.map { try decoded([String].self, from: $0) }
            )
        }
    }

    static func deleteSession(_ db: Database, id: UUID) throws -> Bool {
        try db.execute(sql: "DELETE FROM estimate WHERE session_id = ?", arguments: [id.uuidString])
        try db.execute(sql: "DELETE FROM session WHERE id = ?", arguments: [id.uuidString])
        return db.changesCount > 0
    }

    static func deleteProfile(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM estimate WHERE profile_revision_id IS NOT NULL")
        try db.execute(sql: "DELETE FROM active_profile")
        try db.execute(sql: "DELETE FROM profile_revision")
    }
}
