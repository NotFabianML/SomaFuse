# SomaFuse V1 validation protocol

## Scope

Evaluate whether Apple Watch context adds useful information to Xiaomi Mi Body Composition Scale 2 weight and magnitude readings. Treat magnitude as a device signal whose meaning and availability must be verified for the specific hardware and integration. Evaluate composition estimates only against an appropriate independent reference. Avoid diagnostic and clinical claims.

## Study design

Begin with synthetic fixtures and personal evaluation only. Any future participant research requires independent ethics review and voluntary adult consent before recruitment. Before collection, document the research purpose, data fields, retention period, access controls, withdrawal process, and any applicable ethics review. Require explicit study consent and separate platform permissions. No automatic collection, background uploads, or retrospective imports without explicit authorization. Allow withdrawal and deletion according to the consent terms.

Use a participant-initiated session. Record timestamped scale weight and magnitude, device study-local pseudonyms, and only consented Watch context within a predefined time window. Record relevant conditions such as time of day and measurement setup. Mark missing or unsupported signals explicitly. Pair observations within sessions and reject ambiguous matches using a prespecified rule.

## Analysis

Predefine a simple, non-ML baseline using scale readings alone and a fixed context-aware rule using the same readings plus Watch context. Specify the outcome, context window, thresholds, exclusions, and metrics before inspecting holdout data. Use early sessions for rule development and reserve later sessions as a temporal holdout. Compare both methods on identical eligible pairs; report coverage, exclusions, and missingness. Report paired differences and uncertainty by participant, with sensitivity checks for measurement conditions and missing context. Treat findings as exploratory if sample size is limited.

## Calibration and interpretation

Use repeated measurements under stable conditions to assess repeatability. Repeatability alone does not establish accuracy. Assess weight accuracy only against an appropriate independently calibrated reference, documenting its uncertainty and measurement timing. Without a valid reference for magnitude, report signal stability only. Follow manufacturer setup and calibration instructions. Never silently alter device calibration or apply an unvalidated correction to user-facing readings.

Keep study outputs separate from health advice. Review anomalous readings, device compatibility, and privacy handling before expanding the study. Publish limitations and do not promote context rules into production without a separate review.

## Harness (T016)

`Research/validation` is an offline, stdlib-only Python harness over synthetic fixtures. See its README for run steps.

- Repeatability: sample standard deviation and coefficient of variation of device readings per condition, plus pooled within-condition SD. Conditions with fewer than 2 readings are reported as insufficient. Repeatability is not accuracy.
- Paired bias: mean of device minus reference, with a 95% interval from the Student t distribution (df 1 to 30 tabulated; the df 30 value, 2.042, is used above that, which is slightly conservative).
- MAE: mean absolute paired difference.
- Coverage: eligible pairs over total sessions, with excluded counts by reason: `missing_device`, `missing_reference`, `reference_outside_window`.
- Pairing window: a reference more than 300 seconds from the device timestamp is ambiguous and excluded.
- Temporal holdout: sessions sorted by time, earliest 70% for development, remaining 30% holdout, no shuffling. Development metrics are exploratory. Conclusions use holdout only.
- Insufficient reference: fewer than 10 eligible holdout pairs yields `inconclusive: insufficient reference` and no paired metrics.
- Swift parity: `fixtures/bmi_cases.json` is evaluated by Python and by Swift BMI v1 (tolerance 1e-9, unavailable cases must match).
- Limits: synthetic data only, one participant per fixture, no multiplicity or covariate adjustment, no ML. Thresholds are placeholders to be reviewed before any real data use.

## Calibration and fusion (T017)

`Research/calibration` evaluates a personal offset and a fixed fusion rule against the raw scale baseline. It reuses `Research/validation` metrics, pairing and temporal split. Everything is deterministic, stdlib-only and has no ML. Protocol version 1 is the `PROTOCOL` constant in `calibration/protocol.py`, fixed before any holdout is inspected.

- Baseline: raw scale reading, no correction.
- Comparable: condition `morning-fasted` with an independent reference within 300 seconds, as in T016.
- Personal offset v1 (`personal-offset`, version 1): mean of reference minus device over comparable development pairs only (earliest 70%). Needs at least 10 pairs, otherwise no offset and baseline is used. The model records protocol version, fitted-on window, n, offset and 95% interval.
- Holdout: comparable pairs in the later 30%, at least 10 or the result is `inconclusive`. Offset beats baseline only if holdout MAE improves by more than 0.05 kg. Bias is reported for both.
- Drift: if holdout baseline bias differs from development baseline bias by more than 0.3 kg, the offset is withdrawn, baseline is used and the result is `not_improved`.
- Reset: an explicit reset clears the model, records the event and the discarded model, and returns baseline readings.
- Fusion rule `exclude-after-workout` (version 1): a reading is excluded if a workout ended in the context 0 to 6 hours before it. Evaluated on holdout by comparing baseline on all comparable pairs with the fused retained pairs, with coverage reported. No learned weights.
- Report: `python3 -m calibration report <fixture>` prints JSON with `offset`, `fusion`, `reset_check` and a `conclusion` of `improved`, `not_improved` or `inconclusive` plus reasons. `improved` if either method improves, else `inconclusive` if either is inconclusive, else `not_improved`.

Limitations: fixtures are synthetic, one participant each and built to exercise the rules. Results make no accuracy claim about any scale, person or device. Thresholds are placeholders pending review. Nothing here changes user-facing readings. No offset or fusion rule may be promoted to production without a separate review on real, consented, independently referenced data. If real data is inconclusive, publish that and the limitations rather than a correction.

## Voluntary collaboration protocol (T019)

Draft for independent review. It is not legal advice and approves nothing. V1 has no recruitment, no automatic sharing and no in-app enrollment.

### Purpose

Test whether Apple Watch context adds useful information to scale readings, per the study design above. Exploratory only. No diagnostic or clinical claims.

### Eligibility

Adults only. Participation is voluntary. No incentive that pressures consent. No minors.

### Consent

- Separate from app and platform permissions (Bluetooth, HealthKit). Granting one never implies the other.
- Explicit opt-in per study. No pre-checked boxes.
- Versioned. Store the consent text version and the decision date. A new version needs new consent.
- Revocable at any time with no penalty.

### Withdrawal and deletion

- Withdrawal stops further collection at once.
- On request, delete the participant's study data and pseudonym map. State what cannot be recalled once shared in aggregate.
- Confirm deletion to the participant. Target time: `[TBD by reviewer]`.

### Retention and access

- Retention period: `[TBD by ethics review]`. Delete or re-review at expiry.
- Access: named study staff only, least privilege, encrypted storage, access log.
- No sale or advertising use. No transfer outside the approved protocol.

### De-identification

- Replace participant and device identifiers with study-local pseudonyms. Keep the pseudonym map apart from the data, under separate access.
- Drop direct identifiers: names, contacts, account IDs, Apple Health identifiers, device addresses.
- Drop source keys and sample IDs. Do not export raw platform identifiers.
- Coarsen exact timestamps to a date or a relative day. Keep only the within-session gap needed for pairing.
- No free text. Use fixed categories for conditions.
- Small cells and rare traits may still re-identify. Reviewer decides what to suppress.

### Data minimization

Allowed fields: pseudonymous session ID, relative day, condition category, device weight, device magnitude (if verified), consented Watch context summary, reference value, within-session reference gap, missing reason. Nothing else.

### Independent ethics review checklist

Complete every item before any recruitment. All items stay unchecked in this draft.

- [ ] Independent ethics committee or equivalent reviewed the protocol.
- [ ] Review covers the applicable jurisdiction and privacy rules.
- [ ] Purpose, data fields and analysis plan are fixed before collection.
- [ ] Consent text is plain, versioned and reviewed in English and Spanish.
- [ ] Consent is separate from platform permissions.
- [ ] Withdrawal and deletion process is tested end to end.
- [ ] Retention period and deletion trigger are set.
- [ ] Access controls and storage security are approved.
- [ ] De-identification method is approved and re-identification risk assessed.
- [ ] Adult-only eligibility check is defined.
- [ ] Risks, burden and any incentive are assessed.
- [ ] Incident and breach response owner is named.
- [ ] No automatic sharing or background upload is confirmed in the build.

### Synthetic validation

`python3 -m validation deidentify <fixture>` in `Research/validation` exports de-identified rows from a synthetic fixture. Pseudonyms are held in memory only. Timestamps become day offsets from the first session. A test checks that no identifiers or original timestamps remain and that the report metrics match the source fixture.
