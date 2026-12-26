# Acceptance runbook

## T001 local build

Use Xcode 26 or later with an iOS 26+ simulator runtime. If the command line defaults to the standalone Command Line Tools, set `DEVELOPER_DIR` to the full Xcode developer directory for this session.

```sh
xcodebuild -project SomaFuse.xcodeproj -scheme SomaFuse -showdestinations
xcodebuild test -project SomaFuse.xcodeproj -scheme SomaFuse \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" -parallel-testing-enabled NO
```

Set `SIMULATOR_UDID` to an available identifier from the first command. The smoke test launches Today in English and Spanish using simulator signing. For physical launch, renewal and the separate HealthKit signing probe, use the [personal build steps](../../RELEASE.md#personal-iphone-build).

## Simulator verification

Set `SOMAFUSE_FAKE_SCALE=1` in the Xcode scheme’s Run environment for a Debug build. Start a scale weigh-in in Today and confirm it. The fake scale replays a synthetic Mi Scale weigh-in (70 kg, 500 ohms) through the real `MeasurementSession`.

`testFakeScaleWeighInShowsImpedanceEstimates` covers saving the weigh-in and showing impedance estimates in Lab. A simulator check with Health export enabled recorded a SomaFuse weight in Health > Metabolic Health > Weight.

The replay uses no Bluetooth. It cannot verify the physical scale’s measurement frequency or electrodes.

## T013 to T015 Apple Health wiring

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project SomaFuse.xcodeproj -scheme SomaFuse \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" -parallel-testing-enabled NO CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO
```

Ad-hoc signing embeds the HealthKit entitlement on the Simulator. The CI form with `CODE_SIGNING_ALLOWED=NO` still builds. The UI test only checks that Profile shows `health-connect` and `health-export` off, and must not trigger a Health prompt. For a manual check, tap Connect Apple Health and confirm the Workouts and Sleep read sheet shows the usage string. Real samples, write authorization, VoiceOver audio and Spanish prompts wait for #1 and a device.

## T010 equation registry

Set `DEVELOPER_DIR` to the full Xcode directory, then run `swift test` in `Packages/Science`. The synthetic Swift Testing suite covers BMI units and provenance, missing profile or height, conflicting samples, topology, frequency, magnitude versus resistance and reactance, and refused models.

## T014 weight export

The policy and queue tests use synthetic sessions and a fake writer, so no HealthKit authorization or entitlement is needed. `HealthKitWeightWriter` is only compiled, not run.

```sh
swift test --package-path Packages/Devices/WeightExport
cd Packages/Devices/WeightExport
xcodebuild build -scheme SomaFuseWeightExport -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
```

Synthetic tests cover the persisted queue, pending Health deletes, opt-out mid-batch and relaunch after erase during a write. On 2026-12-25, Health export wrote nothing before #108. Recheck writes after #108. Authorization and deletes still need verification.

## T011 output catalog

The same `swift test` run in `Packages/Science` covers `OutputCatalog.v1`: 13 unique outputs, reasons for every unavailable output, muscle mass never linked to fat-free mass, BMI estimated and weight measured. Composition estimates appear in Lab as unverified research estimates (#103); none is verified.

On 2026-12-25, Profile birth date and sex persisted. Lab showed “Needs a different measurement frequency” before #109. With #109, unverified impedance estimates can proceed with a recorded 50 kHz assumption.

## T006 Xiaomi decoding

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/Devices/Xiaomi
```

Synthetic frames only. Real device frames are not covered and wait for #5. Scale saves are idempotent in the app model.

## T007 foreground measurement session

The session locks to the first scale sender that starts a candidate (#122, #123). Check that another sender cannot update the candidate.

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/Devices/Session
cd Packages/Devices/Session
xcodebuild build -scheme SomaFuseSession -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
```

A fake scanner with synthetic frames covers permission denial, Bluetooth off, timeout, cancellation, repeat frames, late impedance and weight only. It also covers a final impedance frame after the normal settle window and weight-only fallback when the impedance window or overall timeout expires. The `xcodebuild` run compiles the CoreBluetooth scanner. Session cancellation and Bluetooth state changes are hardened. The real radio, permission prompt and scale are not covered by these tests.

## T004 local storage

The tests use synthetic data in temporary directories. Use the same full Xcode environment as T001.

```sh
cd Packages/Storage
swift test
```

They cover migration, rollback after a failed migration or an injected protection failure inside a migration, failed transactions, relaunch, backup exclusion on the directory, database and sidecars, deletion with sidecars and `secure_delete`. Rerun on a simulator with `xcodebuild test -scheme SomaFuseStorage -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO`. On the Simulator and macOS, file protection is reported as `unavailableOnPlatform`. Physical file-protection enforcement, locked-device behavior and real backup exclusion need a physical iPhone and are not covered.

## T016 validation harness

In `Research/validation`, run `python3 -m unittest discover -s tests -t .` and `python3 -m validation report fixtures/paired_sessions.json`. Expect a conclusive holdout. Run the report on `fixtures/sparse_reference.json` and expect `inconclusive: insufficient reference`. Then run `swift test` in `Packages/Science` to check BMI parity against `fixtures/bmi_cases.json`. The same unittest run checks Wu 2015 fat-free mass parity at 1e-9 against `fixtures/wu_cases.json` (`python3 -m unittest discover -s tests -t .`). Both suites also check Watson total body water and Janssen skeletal muscle mass against `fixtures/watson_cases.json` and `fixtures/janssen_cases.json` at 1e-9 kg, including age bounds and missing inputs. Both suites also check Mifflin–St Jeor resting energy expenditure and BMI 22 reference weight using synthetic shared fixtures at 1e-9 kcal/day and 1e-9 kg, respectively.

## T025 stock-app parity

The Python suite checks every output in `fixtures/mi_fit_stock_cases.json` exactly against values generated by running the MIT-licensed lolouk44 reference. Synthetic inputs use kilograms, centimeters, years and ohms. Within the adult fixture bounds, the female BMR formula stays below 2,996 kcal/day, so its jump to 5,000 kcal/day is unreachable. The female fat-scale tiers and BMI score branch for ages under 18 are also unreachable. This check provides synthetic parity evidence for [#136](https://github.com/NotFabianML/SomaFuse/issues/136).

Check Lab Summary for Zepp order, “From your scale's app” formula rows beside equal research rows with badges, and “Scale app range” bands where applicable. Check Technical for the full entry list and “Stock app compatible” badges. The full simulator UI suite passed 8/8. Owner device look pending.

For the Lab parity review, check that cards with a stock estimate appear above “More from research” and that the vendor lean body mass coefficient appears only in Technical. Check Summary, entry detail, history rows and the history sheet with pounds or jin selected. Body type should show only the localized category. The stock outcome regression test covers missing height, age and sex separately. This review still needs simulator and device verification.

## T017 calibration and fusion

In `Research/calibration`, run `python3 -m unittest discover -s tests -t .`, then `python3 -m calibration report fixtures/calibration_improved.json` (expect `improved`), `fixtures/calibration_drift.json` (expect `not_improved`, offset withdrawn) and `fixtures/calibration_sparse.json` (expect offset `inconclusive`). Fixtures are synthetic. No physical test applies.

## T018 spectroscopy fixtures

Set `DEVELOPER_DIR` to the full Xcode directory, then run `swift test --package-path Packages/Science`. The `SomaFuseSpectraTests` suite uses synthetic Cole spectra and covers parameter recovery, modest noise, a two-dispersion and a patternless spectrum rejected, single frequency, too few frequencies, missing phase and non-finite values. No hardware is involved.

## T013 Health context

Trends refreshes workout flags when the app returns to the foreground. Apple Health export shows the not-authorized message when sharing is denied (#127).

Set `DEVELOPER_DIR` to the full Xcode directory, then run `swift test --package-path Packages/Devices/Health`. The `HealthContextTests` suite uses synthetic samples and covers empty results, overlapping sleep, source filtering with self-import exclusion, deletion and delayed deltas, and time zone night boundaries. In `Packages/Devices/Health`, run `xcodebuild build -scheme SomaFuseHealthContext -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO` to compile the HealthKit reader. Authorization, revocation and real samples need a signed device and are not run.

## T008 manual reading

Ownership shows “Source: Mi Body Composition Scale 2 XXXX” using the last four hex digits of the per-app CoreBluetooth UUID. The label is never stored.

Manual check: on Today, tap the bottom Weigh with scale action and confirm it opens the scale flow. Tap the toolbar plus, enter a weight, tap Save, and confirm the change since the previous reading appears.

Run the T001 command. `LabUITests/testEnglishReadingLabHeightAndResetFlow` and `CaptureUITests/testSpanishReadingIsSavedOnceAndSurvivesRelaunch` enter a synthetic weight, confirms ownership, saves, relaunches and checks one reading with value, unit and source. `testEnglishReadingLabHeightAndResetFlow` also taps `weigh-scale` first. The simulator has no usable Bluetooth, so it expects the `scale-failure` message and checks that `scale-manual` opens manual entry. On 2026-12-25, a barefoot scale weigh-in saved weight and impedance. T008 is closed. Debug builds read `SOMAFUSE_STORE_NAME` so each UI test uses its own empty store. Release builds always use the default store.

## T020 exports

Storage half; the Profile UI is covered below. With the full Xcode environment, run `swift test` in `Packages/Storage`. The `PortableExportTests` suite uses synthetic data and covers JSON v1 round trip with referential integrity and a rejected unknown schema version, the exact CSV v1 header, interval bounds in `value_lower` and `value_upper`, no export file written after `eraseAll()`, ISO 8601 timestamps with the capture offset, decimal points, blank unavailable values, RFC 4180 quoting and formula protection, removal of the partial file on cancellation, `purgeTemporaryExports()` and removal of the export directory by `eraseAll()`. Exports go to `Exports/` inside the protected, backup-excluded store directory. Share-sheet handoff, warnings and field preview need the Profile UI and a physical device and are not covered.

## T020 profile controls

Run the T001 command. `testEnglishReadingLabHeightAndResetFlow` erases local data from Profile and relaunches to an empty Today screen. Exports are purged when the export sheet closes and on next launch.

## T019 research protocol

In `Research/validation`, run `python3 -m validation deidentify fixtures/paired_sessions.json`. Expect pseudonymous IDs and 2000-based day-offset timestamps with no original IDs or dates. Unit tests check metric parity. The ethics checklist in `docs/VALIDATION.md` stays unchecked until independent review.

## T012 Lab

History rows open a detail with the stored value, model ID and version, evidence, stored inputs and assumptions (#124). Migration `v3-estimate-assumptions` stores each estimate’s assumption text locally. Older rows show “Not recorded.” Exports include optional assumptions. Lab mass estimates follow the weight display unit (#125). Issue #11 is closed.

Run the T001 command. `testEnglishReadingLabHeightAndResetFlow` checks that Lab asks for height, adds 175 cm and expects BMI 22.9, then changes height to 180 cm and expects BMI 21.6 with 22.9 kept as an earlier result.

## T015 trends

The Trends band is labeled “Uncertainty of the average” and shows the standard error of the rolling mean (#125). Missing Spanish chart strings were added (#126).

Workout flags use one batched Health query and are not run against real samples. Run `swift test` in `Packages/Science` for the rolling mean (sparse history, trailing window, missing days, kg/lb/jin unit switches). Both UI flows also open Trends and expect the chart.

Manual check: in Trends, switch between 1M, 3M, 1Y and All and confirm the points change. Drag across the chart and confirm the value and date update.

On 2026-12-25, Trends showed readings without prompts and chart scrubbing worked.

## Feature acceptance scenarios

Run each scenario after its linked feature ships. T002 tracks CI.

1. Replay the [fixture](../../DEVICES.md) twice, confirm once and reopen offline. Expect one session with matching units. Remove impedance and verify missing reasons.
2. Run Lab with synthetic profile revisions. Ensure the historical result is unchanged and unsupported models stay unavailable.
3. Test HealthKit denial and optional weight writes on a dedicated test setup. Verify no export by default and one record after retry. Avoid real health stores for synthetic data.
4. Run synthetic reference comparisons. Inspect coverage and verify missing references suppress conclusions.
5. Export, cancel, delete and relaunch. Verify referential integrity and empty local storage after reset. Repeat in Spanish, light and dark mode, and large text.

Record build revision, OS, anonymized outcome and limitations per issue. Physical Bluetooth acceptance requires the real scale.

## T021 accessibility audit

The full UI suite, including `performAccessibilityAudit()`, passed on a freshly erased simulator (#128). At the largest text size, the pinned weigh-in area covers about 30% of Today. The Trends y-axis unit touches the top tick. Reduce Transparency and VoiceOver audio could not be tested on the simulator.

On 2026-12-25, the app icon and dark variant passed on iPhone 17 Pro (iOS 27.0.1), the device used for the checks above. The owner deferred VoiceOver, large text and Spanish device checks.

Run the T001 command. `testAccessibilityAudit` saves a synthetic reading, then runs `performAccessibilityAudit()` on Today, Trends, Lab and Profile at the default size and at `AccessibilityXXXL`. It filters only the named false positives listed in [RELEASE.md](../../RELEASE.md#accessibility-audit-record). VoiceOver audio, Switch Control and real Dynamic Type need a physical iPhone.
