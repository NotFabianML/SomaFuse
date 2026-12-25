# Acceptance runbook

## T001 local build

Use Xcode 26 or later with an iOS 26+ simulator runtime. If the command line defaults to the standalone Command Line Tools, set `DEVELOPER_DIR` to the full Xcode developer directory for this session.

```sh
xcodebuild -project SomaFuse.xcodeproj -scheme SomaFuse -showdestinations
xcodebuild test -project SomaFuse.xcodeproj -scheme SomaFuse \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" -parallel-testing-enabled NO
```

Set `SIMULATOR_UDID` to an available identifier from the first command. The smoke test launches Today in English and Spanish using simulator signing. For physical launch, renewal and the separate HealthKit signing probe, use the [personal build steps](../../RELEASE.md#personal-iphone-build).

## T010 equation registry

Set `DEVELOPER_DIR` to the full Xcode directory, then run `swift test` in `Packages/Science`. The synthetic Swift Testing suite covers BMI units and provenance, missing profile or height, conflicting samples, topology, frequency, magnitude versus resistance and reactance, and refused models.

## Feature acceptance scenarios

Run each scenario after its linked feature ships. T002 tracks CI.

1. Replay the [fixture](../../DEVICES.md) twice, confirm once and reopen offline. Expect one session with matching units. Remove impedance and verify missing reasons.
2. Run Lab with synthetic profile revisions. Ensure the historical result is unchanged and unsupported models stay unavailable.
3. Test HealthKit denial and optional weight writes on a dedicated test setup. Verify no export by default and one record after retry. Avoid real health stores for synthetic data.
4. Run synthetic reference comparisons. Inspect coverage and verify missing references suppress conclusions.
5. Export, cancel, delete and relaunch. Verify referential integrity and empty local storage after reset. Repeat in Spanish, light and dark mode, and large text.

Record build revision, OS, anonymized outcome and limitations per issue. Physical Bluetooth acceptance requires the real scale.
