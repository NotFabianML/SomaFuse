# Acceptance runbook

The repository starts with specifications. Run the following after T001 creates the scheme and T002 establishes CI. Use Xcode on macOS with an installed iOS 26+ simulator.

```sh
xcodebuild -project SomaFuse.xcodeproj -scheme SomaFuse -showdestinations
xcodebuild test -project SomaFuse.xcodeproj -scheme SomaFuse -destination "platform=iOS Simulator,id=$SIMULATOR_UDID"
```

Set SIMULATOR_UDID to an available identifier from the first command. Use a local signing team and unique bundle ID for the phone. Never commit provisioning files.

1. Replay the [fixture](../../DEVICES.md) twice, confirm once and reopen offline. Expect one session with matching units. Remove impedance and verify missing reasons.
2. Run Lab with synthetic profile revisions. Ensure the historical result is unchanged and unsupported models stay unavailable.
3. Test HealthKit denial and optional weight writes on a dedicated test setup. Verify no export by default and one record after retry. Avoid real health stores for synthetic data.
4. Run synthetic reference comparisons. Inspect coverage and verify missing references suppress conclusions.
5. Export, cancel, delete and relaunch. Verify referential integrity and empty local storage after reset. Repeat in Spanish, light and dark mode, and large text.

Record build revision, OS, anonymized outcome and limitations per issue. Physical Bluetooth acceptance requires the real scale.
