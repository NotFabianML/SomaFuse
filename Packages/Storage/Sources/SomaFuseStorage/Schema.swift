import GRDB

struct Migration: Sendable {
    let id: String
    let run: @Sendable (Database) throws -> Void
}

enum Schema {
    static let migrations: [Migration] = [
        Migration(id: "v1-local-history", run: createLocalHistory),
        Migration(id: "v2-profile-birth-date-sex", run: addProfileBirthDateAndSex),
        Migration(id: "v3-estimate-assumptions", run: addEstimateAssumptions)
    ]

    static func migrator(_ migrations: [Migration]) -> DatabaseMigrator {
        var migrator = DatabaseMigrator()
        for migration in migrations {
            migrator.registerMigration(migration.id, migrate: migration.run)
        }
        return migrator
    }

    private static func addProfileBirthDateAndSex(_ db: Database) throws {
        try db.execute(sql: """
        ALTER TABLE profile_revision ADD COLUMN birth_date REAL;
        ALTER TABLE profile_revision ADD COLUMN sex TEXT CHECK (sex IS NULL OR sex IN ('female', 'male'));
        """)
    }

    private static func addEstimateAssumptions(_ db: Database) throws {
        try db.execute(sql: "ALTER TABLE estimate ADD COLUMN assumptions_json TEXT")
    }

    private static func createLocalHistory(_ db: Database) throws {
        try db.execute(sql: """
        CREATE TABLE profile_revision (
            id TEXT PRIMARY KEY NOT NULL,
            created_at REAL NOT NULL,
            height_centimeters REAL CHECK (height_centimeters IS NULL OR height_centimeters > 0)
        ) STRICT;

        CREATE TABLE active_profile (
            slot INTEGER PRIMARY KEY NOT NULL CHECK (slot = 1),
            revision_id TEXT NOT NULL REFERENCES profile_revision (id) ON DELETE RESTRICT
        ) STRICT;

        CREATE TABLE session (
            id TEXT PRIMARY KEY NOT NULL,
            captured_at REAL NOT NULL,
            utc_offset_seconds INTEGER NOT NULL CHECK (utc_offset_seconds BETWEEN -64800 AND 64800),
            device_clock_instant REAL,
            device_clock_status TEXT CHECK (device_clock_status IN ('trusted', 'suspect')),
            state TEXT NOT NULL CHECK (state = 'confirmed'),
            CHECK ((device_clock_instant IS NULL) = (device_clock_status IS NULL))
        ) STRICT;
        CREATE INDEX session_captured_at ON session (captured_at);

        CREATE TABLE observation (
            id TEXT PRIMARY KEY NOT NULL,
            session_id TEXT NOT NULL REFERENCES session (id) ON DELETE CASCADE,
            metric TEXT NOT NULL,
            origin TEXT NOT NULL CHECK (origin IN ('measured', 'manual', 'imported')),
            upstream_status TEXT CHECK (upstream_status IN ('measured', 'estimated', 'unknown')),
            input_kind TEXT NOT NULL CHECK (input_kind IN ('scalar', 'interval', 'missing')),
            input_scalar REAL,
            input_lower REAL,
            input_upper REAL,
            input_missing_reason TEXT,
            input_unit TEXT NOT NULL,
            source_provider TEXT NOT NULL,
            source_key TEXT NOT NULL,
            source_acquired_at REAL NOT NULL,
            source_sample_id TEXT,
            UNIQUE (id, session_id),
            CHECK ((origin = 'imported') = (upstream_status IS NOT NULL)),
            CHECK (
                (input_kind = 'scalar' AND input_scalar IS NOT NULL AND input_lower IS NULL AND input_upper IS NULL AND input_missing_reason IS NULL)
                OR (input_kind = 'interval' AND input_scalar IS NULL AND input_lower IS NOT NULL AND input_upper IS NOT NULL AND input_lower <= input_upper AND input_missing_reason IS NULL)
                OR (input_kind = 'missing' AND input_scalar IS NULL AND input_lower IS NULL AND input_upper IS NULL AND input_missing_reason IS NOT NULL)
            )
        ) STRICT;
        CREATE UNIQUE INDEX observation_source_sample
            ON observation (source_provider, source_key, source_sample_id)
            WHERE source_sample_id IS NOT NULL;
        CREATE INDEX observation_metric_time ON observation (metric, source_acquired_at);
        CREATE INDEX observation_session ON observation (session_id);

        CREATE TABLE estimate (
            id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
            session_id TEXT NOT NULL REFERENCES session (id) ON DELETE CASCADE,
            model_identifier TEXT NOT NULL,
            model_version TEXT NOT NULL,
            metric TEXT NOT NULL,
            profile_revision_id TEXT REFERENCES profile_revision (id) ON DELETE RESTRICT,
            capabilities_json TEXT,
            lineage_key TEXT NOT NULL,
            result_value REAL,
            result_unit TEXT,
            unavailable_restrictions TEXT,
            unavailable_quality_flags TEXT,
            UNIQUE (id, session_id),
            UNIQUE (session_id, model_identifier, model_version, metric, lineage_key),
            CHECK (
                (result_value IS NOT NULL AND result_unit IS NOT NULL AND unavailable_restrictions IS NULL AND unavailable_quality_flags IS NULL)
                OR (result_value IS NULL AND result_unit IS NULL AND unavailable_restrictions IS NOT NULL AND unavailable_quality_flags IS NOT NULL)
            )
        ) STRICT;
        CREATE INDEX estimate_profile_revision ON estimate (profile_revision_id);

        CREATE TABLE estimate_input (
            estimate_id INTEGER NOT NULL,
            observation_id TEXT NOT NULL,
            session_id TEXT NOT NULL,
            PRIMARY KEY (estimate_id, observation_id),
            FOREIGN KEY (estimate_id, session_id) REFERENCES estimate (id, session_id) ON DELETE CASCADE,
            FOREIGN KEY (observation_id, session_id) REFERENCES observation (id, session_id) ON DELETE RESTRICT
        ) STRICT, WITHOUT ROWID;
        CREATE INDEX estimate_input_observation ON estimate_input (observation_id);

        CREATE TRIGGER profile_revision_immutable BEFORE UPDATE ON profile_revision
        BEGIN SELECT RAISE(ABORT, 'immutable'); END;
        CREATE TRIGGER session_immutable BEFORE UPDATE ON session
        BEGIN SELECT RAISE(ABORT, 'immutable'); END;
        CREATE TRIGGER observation_immutable BEFORE UPDATE ON observation
        BEGIN SELECT RAISE(ABORT, 'immutable'); END;
        CREATE TRIGGER estimate_immutable BEFORE UPDATE ON estimate
        BEGIN SELECT RAISE(ABORT, 'immutable'); END;
        CREATE TRIGGER estimate_input_immutable BEFORE UPDATE ON estimate_input
        BEGIN SELECT RAISE(ABORT, 'immutable'); END;
        """)
    }
}
