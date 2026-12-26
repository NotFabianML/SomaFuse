# Canonical data model

| Field | Constraint |
|---|---|
| Profile.revision | Immutable local revision ID. One active profile. |
| Profile.inputs | Optional validated model-specific fields, height in cm must be positive when present. |
| Profile.inputs.birthDate | Optional calendar date (UTC midnight, exported as `yyyy-MM-dd`), not in the future and at most 120 years ago. Age in whole years is derived at the session date. |
| Profile.inputs.sex | Optional `female` or `male`, used only as an equation input. Missing keys decode to nil, so older profiles and exports stay readable. |
| Session.id | Unique local UUID. One confirmed record per acquisition. |
| Session.time | UTC capture instant and original offset. Device clock optional and independently flagged. |
| Session.state | idle → scanning → candidate → stable → confirmed. Timeout, cancellation or failure ends acquisition. Manual entry starts at candidate and requires confirmation. |
| Observation.kind | Required metric identifier and compatible canonical unit. |
| Observation.origin | Required measured, manual or imported. Preserve upstream estimation status. |
| Observation.value | Finite scalar or typed interval with ordered endpoints. Missing is explicit and never encoded as zero. |
| Observation.source | Provider, local source key, acquisition time and optional provider sample ID. Deduplicate within source. |
| Estimate.model | Required immutable model identifier and version. |
| Estimate.inputs | Observation references, profile revision and relevant capability snapshot. |
| Estimate.assumptions | Optional list of the model assumptions in force when the estimate was saved (schema v3). Absent on older rows and shown as not recorded. Never recomputed. |
| Estimate.result | Optional finite scalar with unit. Unique per model and input revision. |
| Estimate.reason | Required if result unavailable. Include restrictions and optional quality flags. |

One session owns many observations. Each estimate references its dependencies. Deleting inputs invalidates dependent results. HealthKit export state is keyed by session and source revision. Raw observations remain unchanged by recalculation. A saved estimate stays inspectable after newer weigh-ins: its value, model version, profile revision (height, birth date, sex), observation references and assumptions are read from storage, never recomputed with newer inputs.
