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
