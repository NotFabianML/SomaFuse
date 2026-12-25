# Privacy design and data lifecycle

This describes intended behavior. Verify the shipped implementation before publishing a user privacy policy.

- Keep one profile in protected application storage. Collect only fields required by active models. Support weight-only use without a full profile.
- Use a protected directory excluded from backups for health records, SQLite sidecars and temporary exports. Recheck after migration and roll back on protection failures. Do not log packet contents, identifiers, measurements or profile fields.
- Storage status (T004): `HealthStore` sets `isExcludedFromBackup` ([Apple](https://developer.apple.com/documentation/foundation/urlresourcekey/isexcludedfrombackupkey)) on its dedicated directory, the database and each existing sidecar, then reads the value back. On a physical iOS device it also sets `completeUnlessOpen` file protection and verifies it. The iOS Simulator cannot enforce or read back hardware file protection, so it and macOS report `unavailableOnPlatform` for that check while backup exclusion is still set and read back. Files are secured and verified before migrating and inside each migration transaction before commit, so a protection or backup-exclusion failure rolls that migration back and the precise error is preserved. Setup fails closed with no usable store if either step fails, and existing history is never deleted by a failed setup or migration. The directory must hold only SomaFuse health storage. Erasure removes only the database and its sidecars, then the directory if empty. `secure_delete` is on and the WAL is truncated after a session or profile deletion, so deleted rows are overwritten rather than left in free pages. Backup exclusion, rollback of a migration on an injected protection failure and the platform enforcement report are tested with synthetic data on the macOS host and the Simulator. Physical file-protection enforcement, device-lock protection and real backup or restore behavior are unverified until run on an iPhone.
- Bluetooth (T008): the app scans only while the weigh-in sheet is open, in the foreground, and stops on exit. It stores no peripheral identifiers and uses no background mode. A scale reading is saved only after the user confirms it is theirs.
- Request Bluetooth for a user-started session. Request HealthKit reads by purpose. Minimize retained context and refresh changed or deleted samples. Missing data has unknown cause.
- Health context status (T013): `Packages/Devices/Health` reads only workouts and sleep analysis, read-only, excludes the app's own bundle to prevent self-import, and reports `unavailable` when access is missing. The app requests access only when the user taps Connect Apple Health in Profile; Trends never prompts and shows workout flags only after that request. It retains nothing, and only a non-health `UserDefaults` flag records that access was requested. The `com.apple.developer.healthkit` entitlement and both Health usage strings (English and Spanish) are set. On-device authorization is unverified until the signing gate (#1) clears.
- Allow explicit opt-in for confirmed scale weight writes only. Explain local deletion versus copies in Apple Health and previously shared files. Offer deletion of app-owned records separately where authorized.
- Weight export status (T014): `Packages/Devices/WeightExport` implements the policy, retry queue and HealthKit writer. Export defaults off and only confirmed, scale-measured weight is written, so manual, imported, estimated and unconfirmed results are rejected. Each sample carries a stable `HKMetadataKeySyncIdentifier` beginning `somafuse.weight.`, so readers must skip samples with that prefix and the T013 reader also excludes the app's own bundle to prevent self-import. Deleting a session deletes it locally first, then records a pending Health delete in the persisted queue, restricted to the sample SomaFuse wrote, found by sync identifier and its own source, and drops any pending retry. The pending delete is retried on launch and when the app becomes active until Apple Health accepts it, including when export is off. A pending write first looks for an existing own sample with the same sync identifier, so a crash between the Health save and the queue write cannot create a duplicate. The queue never overwrites a file it failed to read, such as while the device is locked, and retries loading it. Authorization is rechecked on launch, on foreground and before each write. If sharing is no longer allowed, the toggle turns off. It never touches other apps' samples. A failed Health delete (for example revoked access) never blocks the local deletion, and a copy that could not be deleted stays in Apple Health until the delete succeeds or the user removes it there. Erase all data drops pending deletes with the queue. The Profile toggle (default off, stored in `UserDefaults`) requests write authorization when turned on and stays off if denied. After a confirmed scale save the app submits it to the queue; manual readings are never submitted. The queue persists pending retries and written Health sample IDs as JSON in `HealthExportQueue/queue.json`, a sibling of the health store under Application Support, written atomically with `completeUnlessOpen` set at write time on device, in a backup-excluded directory, and deleted if securing or verifying it fails. Erase all data first calls `WeightExportQueue.clear()`, which removes the file before emptying memory so an erased reading cannot be exported later, then erases the store, and only then resets the export toggle and the Health connected flag in `UserDefaults`. Erase does not delete samples already written to Apple Health: they are the user's Health data, and the user can remove them in the Health app. The queue file reuses the Storage package's `SystemFileSecurity` for backup exclusion and `completeUnlessOpen`. Authorization, writes and deletes are untested on a device until gate #1 clears.
- Profile birth date and sex (T011) are optional, stored only on this iPhone in profile revisions, used only as equation inputs, removed by Erase all data, and included in the JSON export when a profile revision is used by an included estimate.
- Support individual and full local deletion, including derived values, write queues, caches and profile data. Invalidate outstanding operations before reset. Document any residual limits.
- Storage status (T020): `HealthStore.export` writes JSON v1 or CSV v1 into a protected, backup-excluded `Exports` directory, removes the partial file on cancellation or error, and `purgeTemporaryExports()` plus `eraseAll()` remove leftovers, and an export that finishes after `eraseAll()` is refused. `App/Profile/ExportView.swift` shows the field preview and a sharing warning before `ShareLink`, and the export is discarded when the sheet closes.
- Show a field preview and warning before CSV or JSON export. Clean up temporary files on completion, cancellation and next launch. No automatic uploads, advertising, telemetry or research enrollment.
- [Apple review rule 5.1.3(ii)](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research) excludes app storage of personal health information in iCloud. Any future iCloud feature must allowlist non-health preferences only, for example appearance. Keep permission and consent state local.

## V2 assessment: iCloud for non-health preferences (T023)

Status: assessment only. No iCloud entitlement, capability or code exists. Recommendation: **defer until a paid Apple Developer Program team exists** and #21 closes.

### Constraint

[Apple review rule 5.1.3(ii)](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research) bars storing personal health information in iCloud. Any sync must carry only a fixed allowlist. Health data, derived values and metadata stay local.

### Proposed allowlist

| Key | Type | Why it is allowed |
|---|---|---|
| Appearance | Enum: system, light, dark | Display choice only. Carries no measurement. |
| Display unit | Enum: kg, lb | A display choice. A unit alone holds no value, date or profile field. |

Language is not on the list. The system already syncs locale per device.

Unit preference is not health data. It becomes sensitive only if stored with a value, date or profile. The rule is therefore: store the enum alone, never beside a measurement.

### Excluded

- All health data: weights, heights, estimates, Trends output and Lab results.
- Derived metadata: model versions, evidence status, session IDs, sync identifiers and export history.
- Consent and permission state: HealthKit authorization, research participation, export opt-in and Bluetooth state. These stay local.
- Profile fields of any kind.

### Paid-team needs

Key-value sync uses [NSUbiquitousKeyValueStore](https://developer.apple.com/documentation/foundation/nsubiquitouskeyvaluestore), which needs the iCloud entitlement. Personal Team builds cannot enable iCloud. Verify this against the current [capability list](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) before any spec. Paid membership is needed for distribution anyway; see [RELEASE.md](RELEASE.md#compliance-baseline).

### Test plan

- **Allowlist enforcement:** writing any key outside the allowlist fails. Unknown keys are ignored on read.
- **No health keys written:** after all preferences are set with synthetic health data present, the remote store holds only allowlisted keys and no measurement values.
- **Sign-out behaviour:** with iCloud signed out, the app keeps local values, shows no error, and writes nothing remote. On sign-in again, only allowlisted values merge. Health data never restores from iCloud.
- **Conflicts:** when remote and local values differ, the rule is last write wins for the two enums. Test both directions.
- **Denial and unavailable store:** the app works fully offline with the store unavailable. No launch path depends on iCloud.
