# Interfaces

## Device adapter

Discovery returns local source handles and capabilities. Each descriptor includes supported metrics, units, acquisition mode, electrode path, frequencies and available magnitude, resistance, reactance or phase. Unknown capabilities remain explicit. Starting a session yields timestamped observations and typed progress or errors. Cancellation is idempotent and releases resources. A device adapter cannot write to the database or select an equation.

## Model

Given an immutable input snapshot, return either eligibility with citations or a list of missing requirements. Evaluation is deterministic and produces a versioned estimate. Incompatible topology, profile or frequency prevents evaluation. Preserve precision until display.

## Portability

JSON v1 contains schemaVersion, sessions, observations, profile revisions used and estimates with lineage. Include only user-selected authorized fields and preserve referential integrity. CSV v1 uses UTF-8 with headers session_id, captured_at, metric, value, value_lower, value_upper, unit, origin, source, model_version, unavailable_reason. Use ISO 8601, decimal point, blanks for unavailable values, proper quoting and spreadsheet formula protection. Exclude hardware addresses and direct identifiers. JSON timestamps are seconds since 2001-01-01 UTC at full precision; CSV timestamps carry the capture UTC offset. Selecting estimates also includes the profile revisions their lineage cites. CSV interval values leave `value` blank, fill `value_lower` and `value_upper` and set `unavailable_reason` to `interval`; estimates use origin `estimated` and `model_version` as `identifier@version`.
