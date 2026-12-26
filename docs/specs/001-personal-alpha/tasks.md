# Implementation tasks

GitHub Issues track current status. This checklist captures the initial plan. Paths are planned targets. Dependencies refer to issue numbers. Start T005 after signing while T002 and T003 run independently.

## Setup

- [x] T001 Bootstrap iOS 26 and verify Personal Team signing in `SomaFuse.xcodeproj` [#1](https://github.com/NotFabianML/SomaFuse/issues/1). Start here. Create Swift 6 shared scheme and local signing overrides. Run on simulator and phone. Probe HealthKit entitlement separately, document renewal and verify a scale-only build.
  - The shared scheme and signing overrides are implemented. The [launch smoke test](quickstart.md#t001-local-build) passed in both languages on the iOS 27.3 simulator. [Physical signing and HealthKit](../../RELEASE.md#personal-iphone-build) remain acceptance gates.
  - Personal Team device build signed with the HealthKit entitlement, installed and launched on iOS 27.0.1 with Xcode 27.3 (record on #1). On device: no prompts at launch, English Bluetooth prompt on Weigh with scale, Health sheet on Connect. Renewal pending.
- [x] T002 [P] Run deterministic CI on macOS in `.github/workflows/ios.yml` [#2](https://github.com/NotFabianML/SomaFuse/issues/2). Requires [#1](https://github.com/NotFabianML/SomaFuse/issues/1). Build without signing, run packages and UI smoke tests on a supported simulator. Pin actions and record Xcode version. Check a failing test blocks integration.
  - Acceptance is recorded in [the CI negative proof](../../CI.md#negative-proof): hosted smoke passed, and a deliberately failing Core package test blocked PR #29 (`mergeStateStatus` BLOCKED).

## Foundation

- [x] T003 [P] Define unit-safe observations and adapter capabilities in `Packages/Core` [#3](https://github.com/NotFabianML/SomaFuse/issues/3). Requires [#1](https://github.com/NotFabianML/SomaFuse/issues/1). Cover the canonical Profile, Session, Observation and Estimate fields with round-trip tests. A synthetic second adapter must compile without changing UI or science. See [the canonical fields](data-model.md) for Profile.revision, Profile.inputs, Session.id, Session.state, Session.time, Observation.kind, Observation.origin, Observation.value, Observation.source, Estimate.model, Estimate.inputs, Estimate.result and Estimate.reason.
- [x] T004 Protect local history and migrate it transactionally in `Packages/Storage` [#4](https://github.com/NotFabianML/SomaFuse/issues/4). Requires [#3](https://github.com/NotFabianML/SomaFuse/issues/3). Use GRDB with foreign keys, uniqueness and backup exclusion. Test a migration, failed transaction, relaunch and deletion including sidecars. See [the canonical fields](data-model.md) for Profile.revision, Profile.inputs, Session.id, Session.state, Session.time, Observation.kind, Observation.origin, Observation.value, Observation.source, Estimate.model, Estimate.inputs, Estimate.result and Estimate.reason.
  - 22 synthetic tests passed on the macOS host and the iOS 27.3 simulator. Physical file protection, locked-device writes and real backup exclusion are verified in [T021](https://github.com/NotFabianML/SomaFuse/issues/21).

## US1

- [x] T005 [P] [US1] Characterize a physical Xiaomi weigh-in in `docs/DEVICES.md` [#5](https://github.com/NotFabianML/SomaFuse/issues/5). Requires [#1](https://github.com/NotFabianML/SomaFuse/issues/1). Confirm model, service, units and flag transitions on device. Compare display and decoded mass. Publish only synthetic equivalents covering stable, incomplete and repeated frames.
  - Debug-only raw frame capture with SOMAFUSE_LOG_FRAMES=1 (#89). First physical weigh-in: decoded weight matched the scale display; impedance arrives in a final frame about 15-20 s after the weight settles, after the session had already ended.
- [x] T006 [US1] Test and implement scale decoding in `Packages/Devices/Xiaomi` [#6](https://github.com/NotFabianML/SomaFuse/issues/6). Requires [#3](https://github.com/NotFabianML/SomaFuse/issues/3), [#5](https://github.com/NotFabianML/SomaFuse/issues/5). Write fixtures before parser. Reject truncated or invalid frames. Test kg, lb, jin, missing impedance, invalid clock, removal and late impedance.
  - Decoder and synthetic fixtures implemented from documented layout; device confirmation waits for [#5](https://github.com/NotFabianML/SomaFuse/issues/5).
  - Session hardening on develop: decoder rejects invalid frames before any save; real frames still wait for [#5](https://github.com/NotFabianML/SomaFuse/issues/5).
- [x] T007 [US1] Build foreground measurement sessions in `Packages/Devices/Session` [#7](https://github.com/NotFabianML/SomaFuse/issues/7). Requires [#6](https://github.com/NotFabianML/SomaFuse/issues/6). Test permission denial, Bluetooth off, timeout and cancellation. Stop scanning on exit. Merge repeat frames and late impedance into one candidate. Allow weight only.
  - The session locks to the first scale sender that starts a candidate (#122, #123). The per-app CoreBluetooth UUID stays in memory for the session.
  - Session logic, CoreBluetooth scanner and fake-scanner tests implemented; device run waits for [#5](https://github.com/NotFabianML/SomaFuse/issues/5).
  - Cancellation and Bluetooth state changes are hardened and tested with a fake scanner; no device run yet.
- [x] T008 [US1] Deliver bilingual onboarding and first saved reading in `App/Today` [#8](https://github.com/NotFabianML/SomaFuse/issues/8). Requires [#4](https://github.com/NotFabianML/SomaFuse/issues/4), [#7](https://github.com/NotFabianML/SomaFuse/issues/7). Create EN and ES strings, one optional profile and a manual fallback. Confirm ownership on shared scales. Save once, reopen offline and show source and units.
  - Ownership shows “Source: Mi Body Composition Scale 2 XXXX” using the last four hex digits of the per-app CoreBluetooth UUID. The label is never stored.
  - Manual path shipped: empty-state onboarding, optional height profile, confirmed manual weight saved once to `HealthStore`, reopened offline with source and units. UI test passes in English and Spanish on the iOS 27.3 simulator.
  - Scale capture includes ownership confirmation. The simulator shows the unsupported fallback.
  - Scale saves are idempotent and keep the captured time. On 2026-12-25, a barefoot weigh-in saved weight and impedance on iPhone 17 Pro (iOS 27.0.1).
  - Today: bottom Weigh with scale action, toolbar Save on manual entry, manual fallback while scanning, change since previous reading, delete errors surfaced, history limited to 14.

## US2

- [x] T009 [P] [US2] Map Zepp metrics and verify baseline permissions in `docs/RESEARCH.md` [#9](https://github.com/NotFabianML/SomaFuse/issues/9). Requires [#5](https://github.com/NotFabianML/SomaFuse/issues/5). Compare each advertised metric with the installed Zepp version. Record definition, source, unit, licensing and unavailable reasons. Prioritize muscle mass. Keep personal values private.
  - Zepp metric list and SomaFuse status recorded in RESEARCH.md (no personal values).
- [x] T010 [P] [US2] Build equation eligibility and provenance tests in `Packages/Science/Registry` [#10](https://github.com/NotFabianML/SomaFuse/issues/10). Requires [#3](https://github.com/NotFabianML/SomaFuse/issues/3). Implement Estimate fields and test missing profile, invalid height, path, frequency, magnitude versus resistance and reactance. Verify BMI and refuse incompatible MyOhm equations. See [the canonical fields](data-model.md) for Estimate.model, Estimate.inputs, Estimate.result and Estimate.reason.
- [x] T011 [US2] Implement compatible composition and muscle estimates in `Packages/Science/Composition` [#11](https://github.com/NotFabianML/SomaFuse/issues/11). Requires [#9](https://github.com/NotFabianML/SomaFuse/issues/9), [#10](https://github.com/NotFabianML/SomaFuse/issues/10). Check independent numerical fixtures and boundary cases for eligible models. Distinguish muscle from fat-free mass. Return a reason for every unsupported Zepp metric. Preserve versions.
  - Water estimates record that 1 L equals 1 kg. Models share impedance selection and use distinct refusal flags (#105).
  - Unverified impedance estimates can proceed with a recorded 50 kHz assumption (#109).
  - Matias 2021 FFM (`matias-2021-ffm`, ages 18–40, athletes) shown in Lab as a second unverified comparison next to Wu (#102, #105). Mi Scale 2 validation remains open.
  - Wu 2015 FFM entry, calculator and Python parity added; evaluable in Lab as unverified since #103. Age and sex are in the profile (#98); T005 confirmed |Z| on the device; T009 mapping is recorded.
  - Output catalog v1 documents all 13 outputs with typed reasons, shown in Lab in English and Spanish The catalog still counts only verified models as available.
  - Lab shows unverified composition estimates (Wu FFM, fat mass and %, Watson water, Janssen skeletal muscle, Mifflin resting energy, BMI 22 reference weight) with equation, inputs and citation; Today unchanged (#98, #103).
- [x] T012 [US2] Expose Lab comparisons and raw inputs in `App/Lab` [#12](https://github.com/NotFabianML/SomaFuse/issues/12). Requires [#8](https://github.com/NotFabianML/SomaFuse/issues/8), [#11](https://github.com/NotFabianML/SomaFuse/issues/11). Render provenance, assumptions, citations, model changes and missing reasons in both languages. Show side-by-side eligible estimates with no inferred truth ranking.
  - History details show the stored value, model ID and version, evidence, stored inputs and assumptions (#124). Migration `v3-estimate-assumptions` stores assumption text locally. Older rows show “Not recorded.” Exports include optional assumptions.
  - Lab mass estimates follow the weight display unit (#125). Issue #11 is closed.
  - Lab Summary uses plain-language cards, including From your scale and Not available yet. Technical shows equations and inputs (#114).
  - Lab Summary and Technical compare available values with the immediately preceding reading. Estimates use the same model version and active profile for both readings. [#200](https://github.com/NotFabianML/SomaFuse/issues/200)
  - Profile groups About you, Units, Apple Health and Your data (#115).
  - The Debug fake scale UI test checks that a synthetic weigh-in produces impedance estimates in Lab (#117).
  - Lab prompts for birth date and sex together (#105). The Spanish UI test covers both Profile fields and Lab’s unverified estimates (#107).
  - Lab v0 renders every registry entry from the latest reading in English and Spanish: BMI with weight and height inputs, model version, evidence status and citation, and a localized reason for each unavailable model. Available estimates are persisted per profile revision after each save, so earlier results survive height edits and stay listed in Lab. Compatible composition models wait for [T011](https://github.com/NotFabianML/SomaFuse/issues/11).
  - Lab: store state, actionable Add height, evidence badges; Profile: storage banner, auto export with warning first.
  - Lab: per-model history with Model changed and Profile changed markers (#88).

- [ ] T025 Zepp parity: stock-compatible tier, research alternatives and Lab presentation [#136](https://github.com/NotFabianML/SomaFuse/issues/136)
  - Port the MIT-licensed formulas with attribution in Notices. Test against synthetic fixtures generated from the original code. Cover missing inputs and boundary cases.
  - Add FFMI, FMI and Cunningham BMR using Wu FFM. Show the Janssen topology assumption. Present stock and research estimates side by side in Lab with English and Spanish evidence labels. Check Dynamic Type, VoiceOver and reduced motion.
  - #138 adds 12 `mi-fit-stock-*` entries from the MIT-licensed lolouk44 formulas, plus FFMI, FMI and Cunningham BMR.
  - #139 preserves the exact vendor floating-point operation order. All 40 vendor-generated fixture cases and 20,000 random inputs match exactly.
  - #140 follows Zepp order in Lab Summary. The body score card comes first, followed by weight, BMI, body fat, muscle, body water, protein, basal metabolism, visceral fat, bone mass, metabolic age, ideal weight and body type. “More from research” follows with skeletal muscle, fat-free mass, fat mass, FFMI and FMI.
  - Parity cards show the stock app formula row alongside equally presented research rows with badges. Applicable cards show a “Stock app range” band. Technical lists every entry and marks stock entries “Stock app compatible.”
  - The full simulator UI suite passed 8/8. Owner device look pending.

## US3

- [x] T013 [P] [US3] Read optional Apple Health context in `Packages/Devices/Health` [#13](https://github.com/NotFabianML/SomaFuse/issues/13). Requires [#3](https://github.com/NotFabianML/SomaFuse/issues/3), [#8](https://github.com/NotFabianML/SomaFuse/issues/8). Request scoped reads on demand. Handle empty, revoked, overlapping, delayed and deleted samples, time zones and source filtering. Confirm offline flow without access.
  - Trends refreshes workout flags on foreground. Apple Health export shows the not-authorized message when sharing is denied (#127).
  - Context logic and reader implemented. App wiring: Profile has Apple Health with `health-connect`, which requests scoped read access through `HealthKitContextReader.requestAuthorization()`; Trends context reads never prompt. HealthKit entitlement and EN/ES usage strings added; denial or unavailability shows a message and the app keeps working. On-device authorization waits for #1
  - Workout flags are queried in one batched HealthKit range query; Health reads and revocation are untested on a device.
- [x] T014 [US3] Offer measured weight writes to HealthKit in `Packages/Devices/WeightExport` [#14](https://github.com/NotFabianML/SomaFuse/issues/14). Requires [#13](https://github.com/NotFabianML/SomaFuse/issues/13). Default off. Verify opt-in, retries, deletion semantics and prevention of self-import. Reject manual, estimated or unconfirmed results.
  - Simulator verification showed a SomaFuse weight in Health > Metabolic Health > Weight (#117).
  - Export rechecks consent for each write. Erase invalidates saves in progress (#118).
  - Export proceeds if duplicate lookup fails. Profile shows a write-failure message (#108). The 2026-12-25 device run wrote nothing before #108. Recheck pending.
  - Export policy, queue and writer implemented. App wiring: Profile toggle `health-export` (default off, `UserDefaults`) requests write access when turned on; a confirmed scale save is submitted through `WeightExportQueue` when on, and manual readings are never submitted. The queue and written sample IDs persist in a protected, backup-excluded JSON file; deleting a reading also deletes the SomaFuse-written Health sample (best effort, never blocks local delete); erase all clears the queue file and export/connected preferences but leaves Health samples. On-device writes and deletes wait for #1
  - Export retries check current opt-in before each save. Erase clears the persisted queue and invalidates in-flight results. Two synthetic regressions cover opt-out mid-batch and queue state after erase and relaunch. Health delete, erase and writes are untested on a device.
- [x] T015 [US3] Build accessible trends and measurement context in `App/Trends` [#15](https://github.com/NotFabianML/SomaFuse/issues/15). Requires [#12](https://github.com/NotFabianML/SomaFuse/issues/12), [#13](https://github.com/NotFabianML/SomaFuse/issues/13). Test sparse history, missing days, unit switches and model breaks. Render raw points and labeled rolling summary. Flag recent workouts without modifying readings.
  - The band is labeled “Uncertainty of the average” and shows the standard error of the rolling mean (#125). Missing Spanish chart strings were added (#126).
  - The Trends summary shows latest weight, change over the selected range and average. The chart uses a plain-language legend. The Details toggle shows the variation band. BMI over time can be expanded (#116).
  - On 2026-12-25, Trends showed readings without prompts and chart scrubbing worked on device.
  - Window picker (7/14/30/90 d) and SE band in Trends.
  - Trends v0: raw readings and a labeled 7-day rolling mean (`rolling-mean-7d` v1, at least 3 readings, no gap filling) in the latest reading's unit, with chart mark accessibility in English and Spanish. Workout flags: after Apple Health is connected, the latest 60 readings taken within the package's 24-hour window after a workout get a diamond mark and a `Workout earlier` row (SF Symbol plus text) without changing values; real samples are untested; model-break markers wait for persisted estimates.
  - Trends stay unit-safe across kg, lb and jin switches; flags use the batched query; device Dynamic Type and VoiceOver checks remain.
  - Trends: 1M/3M/1Y/All ranges, scrubbing, raw line, workout legend and BMI model-change markers.
  - UI test covers ranges, the average chart, no Health prompt and See all in Trends (#87).

## US4

- [x] T016 [P] [US4] Implement reproducible validation and paired comparisons in `Research/validation` [#16](https://github.com/NotFabianML/SomaFuse/issues/16). Requires [#10](https://github.com/NotFabianML/SomaFuse/issues/10). Run synthetic Python fixtures against Swift. Report repeatability, paired bias, MAE and coverage. Separate temporal holdout and reject insufficient reference data.
  - Evidence: `Research/validation` harness, 5 Python unittest tests and Swift BMI parity test pass on synthetic fixtures; see PR for counts.
- [x] T017 [US4] Evaluate deterministic fusion and personal calibration in `Research/calibration` [#17](https://github.com/NotFabianML/SomaFuse/issues/17). Requires [#15](https://github.com/NotFabianML/SomaFuse/issues/15), [#16](https://github.com/NotFabianML/SomaFuse/issues/16). Predefine comparable conditions and a baseline. Fit a versioned personal offset only with independent paired data. Test holdout, reset, drift and fallback. Publish limitations if inconclusive.
  - Evidence: `Research/calibration` tests pass on synthetic fixtures only; no accuracy claim and no user-facing correction ships, see [VALIDATION](../../VALIDATION.md#calibration-and-fusion-t017).
- [x] T018 [P] [US4] Support spectroscopy research through fixtures in `Packages/Science/Spectra` [#18](https://github.com/NotFabianML/SomaFuse/issues/18). Requires [#10](https://github.com/NotFabianML/SomaFuse/issues/10). Test synthetic complex spectra and known fit parameters. Reject poor fits, single frequency and missing phase. Keep hardware integration out of scope.
  - Evidence: `SomaFuseSpectra` Cole fit tests pass on synthetic spectra, see [quickstart](quickstart.md#t018-spectroscopy-fixtures) and [RESEARCH](../../RESEARCH.md#spectroscopy-harness-t018).
- [x] T019 [P] [US4] Prepare voluntary research collaboration protocol in `docs/VALIDATION.md` [#19](https://github.com/NotFabianML/SomaFuse/issues/19). Requires [#16](https://github.com/NotFabianML/SomaFuse/issues/16). Draft purpose, consent, withdrawal, retention, de-identification and independent ethics review checklist. Validate with synthetic data. No recruitment or automatic sharing.
  - Evidence: protocol drafted in `docs/VALIDATION.md`; `validation deidentify` and its unit test pass on synthetic data. Ethics review checklist remains unchecked by design. No recruitment or sharing.

## US5

- [x] T020 [P] [US5] Ship portable exports and deletion controls in `App/Profile` [#20](https://github.com/NotFabianML/SomaFuse/issues/20). Requires [#4](https://github.com/NotFabianML/SomaFuse/issues/4), [#8](https://github.com/NotFabianML/SomaFuse/issues/8). Test CSV and versioned JSON round trips, export warnings, temporary file cleanup, selective deletion and full local reset. Explain separate HealthKit records.
  - Storage export, cleanup and Profile UI implemented: field preview and sharing warning, swipe or context-menu deletion, full local reset with Apple Health note. Reset UI test passes on the iOS 27.3 simulator.
- [x] T021 [US5] Audit accessibility, privacy and release readiness in `docs/RELEASE.md` [#21](https://github.com/NotFabianML/SomaFuse/issues/21). Requires [#2](https://github.com/NotFabianML/SomaFuse/issues/2), [#14](https://github.com/NotFabianML/SomaFuse/issues/14), [#17](https://github.com/NotFabianML/SomaFuse/issues/17), [#18](https://github.com/NotFabianML/SomaFuse/issues/18), [#19](https://github.com/NotFabianML/SomaFuse/issues/19), [#20](https://github.com/NotFabianML/SomaFuse/issues/20). Run bilingual UI tests and Instruments on device. Verify all privacy and license disclosures, permission strings, measured-only writes, backup exclusions and review notes. Report unresolved gates.
  - The full UI suite, including `performAccessibilityAudit()`, passed on a freshly erased simulator (#128). See the [release audit record](../../RELEASE.md#accessibility-audit-record) for open checks.
  - On 2026-12-25, the icon and dark variant passed on device. The owner deferred VoiceOver, large text and Spanish device checks.
  - Software compliance baseline recorded in [RELEASE.md](../../RELEASE.md#compliance-baseline): privacy manifest reason, export compliance key and open distribution items. Device audit remains.
  - Simulator accessibility audit recorded in [RELEASE.md](../../RELEASE.md#accessibility-audit-record). VoiceOver audio, Switch Control and real Dynamic Type remain device checks.
  - Compliance review in [COMPLIANCE.md](../../COMPLIANCE.md); copy and disclaimer fixes applied in the T021 copy task. The [disclosure audit](../../RELEASE.md#disclosure-audit-2026-12-26) records the source review and remaining gates. Device audit, distribution signing and privacy policy gates stay open.

## V2

- [x] T022 [P] Evaluate an optional watch companion and widgets in `docs/ROADMAP.md` [#22](https://github.com/NotFabianML/SomaFuse/issues/22). Requires [#21](https://github.com/NotFabianML/SomaFuse/issues/21). Assess user benefit, entitlements and lock-screen privacy for widgets, Live Activities, reminders and watchOS. Specify each approved feature separately.
  - Evaluation drafted in ROADMAP.md; awaits #21 before any spec.
- [ ] T023 [P] Assess iCloud for non-health preferences in `docs/PRIVACY.md` [#23](https://github.com/NotFabianML/SomaFuse/issues/23). Requires [#21](https://github.com/NotFabianML/SomaFuse/issues/21). Recheck Apple requirements and paid-team capabilities. Test an explicit allowlist of appearance preferences only. Exclude all health data and derived metadata.
  - The assessment in PRIVACY.md maps every current `@AppStorage` key to the allowlist (2026-12-26). The two-device allowlist test is blocked on a paid team.
  - Assessment drafted in PRIVACY.md; awaits #21 and a paid team.
- [x] T024 [P] Extend longitudinal analysis and model comparisons in `Packages/Science/Trends` [#24](https://github.com/NotFabianML/SomaFuse/issues/24). Requires [#21](https://github.com/NotFabianML/SomaFuse/issues/21). Benchmark longer windows and additional compatible published equations with uncertainty and model-change segmentation. Require reference evidence for claims.
  - A synthetic Trends benchmark checks Python parity (#119).
  - Window variants, SE and model-break segmentation in Packages/Science/Trends; published-equation comparisons wait for #21 and T011.
  - The shared synthetic Trends fixture checks 7-, 14-, 30- and 90-day rolling means and standard errors within 1e-9 kg, with exact sample counts and model breaks. Run `python3 -m unittest discover -s tests -t .` from `Research/validation` and `swift test --package-path Packages/Science` from the repo root. Run `swift test -c release --package-path Packages/Science` to benchmark all four windows on 1,826 daily readings against a 0.5-second host budget.

## Device check 2026-12-26

- Lab Summary and Technical are understandable. The owner rated them much friendlier than before. History detail opens.
- Apple Health connect shows Connecting, then Connected.
- With export on, a weigh-in writes a SomaFuse weight sample that appears in the Health app.
- At the largest text size, Today shows the compact weigh-in button and no clipped text.
- VoiceOver reads Today and Trends.
- Still open: a real workout or short-sleep marker in Trends was not confirmed. Health read revocation and deleted-sample refresh are untested on device. Leaks cannot be measured (Instruments fails on this device). File protection and backup are unchecked.
