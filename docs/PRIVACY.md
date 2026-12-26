# Privacy design and data lifecycle

This describes the app’s data handling. The public privacy policy URL and paid Apple Developer Program team are open. See [COMPLIANCE.md](COMPLIANCE.md).

## Data inventory

| Data | Local use and sharing |
|---|---|
| Scale and manual readings | The protected store holds confirmed readings, including scale weight and impedance when available. It keeps time and source information. JSON and CSV v1 can include readings. |
| Profile | Height, birth date and sex are optional and stored in protected local profile revisions. Birth date and sex serve only as estimate inputs. Weight-only use needs no profile. The Profile export includes readings only. The storage API can include profile revisions referenced by selected estimates in JSON v1. CSV v1 omits birth date and sex. |
| Estimates | Lab shows fat-free mass, fat mass, fat percentage, body water, skeletal muscle, resting energy and BMI 22 reference weight. It cites the published equations and labels the results “Unverified research estimate.” These results stay out of Today and Apple Health. The storage API supports exporting saved estimates. The current Profile export excludes them. |
| Apple Health read data | Profile requests workout, sleep, active energy and resting heart rate access only when the user taps Connect Apple Health. Trends uses workout and short-sleep flags. The app does not save or export HealthKit read samples. |
| Apple Health write data | A separate opt-in defaults off. It permits writes of confirmed scale weights only. Profile fields, manual readings and estimates stay out of Apple Health. The local export queue holds retries and sample identifiers. |

The App Privacy answer is **Data Not Collected**. Leave **Health & Fitness** and **Sensitive Info** unselected. Birth date and sex are personal profile data. They are processed on device, as are readings and estimates. Sharing a file or writing a weight to Apple Health does not give SomaFuse or its partners access to that data. See [Apple’s App Privacy details](https://developer.apple.com/app-store/app-privacy-details/).

## Storage, permissions and deletion

- Use protected, backup-excluded storage for health records, SQLite sidecars and temporary exports.
- Frame logging and the fake scale are DEBUG-only. The supplied Release binary check found no `SOMAFUSE_LOG_FRAMES` string.
- Storage status (T004): `HealthStore` sets `isExcludedFromBackup` ([Apple](https://developer.apple.com/documentation/foundation/urlresourcekey/isexcludedfrombackupkey)) on its dedicated directory, the database and each existing sidecar, then reads the value back. On a physical iOS device it also sets `completeUnlessOpen` file protection and verifies it. The iOS Simulator cannot enforce or read back hardware file protection, so it and macOS report `unavailableOnPlatform` for that check while backup exclusion is still set and read back. Files are secured and verified before migrating and inside each migration transaction before commit, so a protection or backup-exclusion failure rolls that migration back and the precise error is preserved. Setup fails closed with no usable store if either step fails, and existing history is never deleted by a failed setup or migration. The directory must hold only SomaFuse health storage. Erasure removes only the database and its sidecars, then the directory if empty. `secure_delete` is on and the WAL is truncated after a session or profile deletion, so deleted rows are overwritten rather than left in free pages. Backup exclusion, rollback of a migration on an injected protection failure and the platform enforcement report are tested with synthetic data on the macOS host and the Simulator. Physical file-protection enforcement, device-lock protection and real backup or restore behavior are unverified until run on an iPhone.
- Bluetooth (T008): the app scans only while the weigh-in sheet is open, in the foreground, and stops on exit. It stores no peripheral identifiers and uses no background mode. A scale reading is saved only after the user confirms it is theirs.
- Reminders (feature 002): the weekly weigh-in reminder is a local notification only, with no push, badge, background mode or extra entitlement. Notification permission is requested when the user turns the Profile toggle on, after the purpose is shown. Title and body are fixed strings with no readings. `reminderEnabled`, `reminderWeekday` and `reminderMinuteOfDay` live in `UserDefaults` only and are cleared, with the pending request, by Erase all data. These keys stay local like other permission state. On-device delivery is unverified.
- Apple Watch (feature 004): "Show on Apple Watch" in Profile defaults off and lives in `UserDefaults` as `watchSharingEnabled`. When it is on, the iPhone sends one WatchConnectivity `applicationContext` with exactly five fields: `schemaVersion`, `kg` (latest confirmed weight), `date` (its capture time), `previousKg` (the previous confirmed weight, when present) and `unit` (display unit). Estimates, origin, profile, Health data and identifiers are never sent. Turning sharing off or Erase all data replaces the context with `schemaVersion` alone, and erase also turns sharing off. The watch app reads the system-held latest context, never sends readings back and has no HealthKit capability. For the days-since complication it copies only the latest reading date into App Group `UserDefaults` (`group.<watch app bundle id>`, key `lastWeighInDate`) shared with its WidgetKit extension. The complication shows no weight unless the separate "Show weight on watch face" toggle in the watch app is on (default off, stored in the same App Group). While it is on, the watch also copies the latest weight in kg and the display unit (`faceWeightKg`, `faceWeightUnit`) there, and only the rectangular complication shows it. Turning the toggle off removes the weight. A clear context, opt-out or erase removes the date and the weight and resets the toggle. App Groups on a free Personal Team still need checking on a device. Delivery between simulators and on a physical pair is unverified.
- Ownership shows “Source: Mi Body Composition Scale 2 XXXX” using the last four hex digits of the per-app CoreBluetooth UUID. The label is never stored. The UUID stays in memory for the session. SomaFuse does not use a MAC address.
- Each estimate’s assumption text is stored locally when available. The storage API can include it when estimates are selected.
- Request Bluetooth for a user-started session. Request HealthKit reads by purpose. Minimize retained context and refresh changed or deleted samples. Missing data has unknown cause.
- Health context status (T013): `Packages/Devices/Health` reads only workouts, sleep analysis, daily active energy totals and daily resting heart rate means, read-only, excludes the app's own bundle to prevent self-import, and reports `unavailable` when access is missing. The app requests access only when the user taps Connect Apple Health in Profile; Trends never prompts and shows workout and short-sleep flags when samples are available after that request. It keeps derived flags in memory. A `UserDefaults` flag records that the authorization request completed. The `com.apple.developer.healthkit` entitlement and both Health usage strings (English and Spanish) are set. On-device authorization remains open.
- Allow explicit opt-in for confirmed scale weight writes only. Explain local deletion versus copies in Apple Health and previously shared files. Offer deletion of app-owned records separately where authorized.
- Weight export status (T014): `Packages/Devices/WeightExport` implements the policy, retry queue and HealthKit writer. Export defaults off and only confirmed, scale-measured weight is written, so manual, imported, estimated and unconfirmed results are rejected. Each sample carries a stable `HKMetadataKeySyncIdentifier` beginning `somafuse.weight.`, so readers must skip samples with that prefix and the T013 reader also excludes the app's own bundle to prevent self-import. Deleting a session deletes it locally first, then records a pending Health delete in the persisted queue, restricted to the sample SomaFuse wrote, found by sync identifier and its own source, and drops any pending retry. The pending delete is retried on launch and when the app becomes active until Apple Health accepts it, including when export is off. A pending write first looks for an existing own sample with the same sync identifier, so a crash between the Health save and the queue write cannot create a duplicate. The queue never overwrites a file it failed to read, such as while the device is locked, and retries loading it. Authorization is rechecked on launch, on foreground and before each write. If sharing is no longer allowed, the toggle turns off. It never touches other apps' samples. A failed Health delete (for example revoked access) never blocks the local deletion, and a copy that could not be deleted stays in Apple Health until the delete succeeds or the user removes it there. Erase all data drops pending deletes with the queue. The Profile toggle (default off, stored in `UserDefaults`) requests write authorization when turned on and stays off if denied. After a confirmed scale save the app submits it to the queue; manual readings are never submitted. The queue persists pending retries and written Health sample IDs as JSON in `HealthExportQueue/queue.json`, a sibling of the health store under Application Support, written atomically with `completeUnlessOpen` set at write time on device, in a backup-excluded directory, and deleted if securing or verifying it fails. Erase all data first calls `WeightExportQueue.clear()`, which removes the persisted queue before emptying its in-memory state. It then erases the store and removes both Health preferences from `UserDefaults`. Concurrent Health operations during erase remain an open audit item. Erase retains display and view preferences and does not delete samples already written to Apple Health: they are the user's Health data, and the user can remove them in the Health app. The queue file reuses the Storage package's `SystemFileSecurity` for backup exclusion and `completeUnlessOpen`. Authorization and deletes still need device verification. Recheck writes on a device after #108.
- Support individual and full local deletion, including derived values, write queues, caches and profile data. Invalidate outstanding operations before reset. Document any residual limits.
- Storage status (T020): `HealthStore.export` writes JSON v1 or CSV v1 into a protected, backup-excluded `Exports` directory, removes the partial file on cancellation or error, and `purgeTemporaryExports()` plus `eraseAll()` remove leftovers, and an export that finishes after `eraseAll()` is refused. `App/Profile/ExportView.swift` shows the field preview and a sharing warning before `ShareLink`, and the export is discarded when the sheet closes.
- Profile shows a field preview and warning before CSV or JSON export. Cleanup runs on export-sheet dismissal, cancellation and next launch. Shared copies are controlled by their recipients. No automatic uploads, advertising, telemetry or research enrollment.
- [Apple review rule 5.1.3(ii)](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research) excludes app storage of personal health information in iCloud. Any future iCloud feature must allowlist non-health preferences only, for example appearance. SomaFuse does not sync permission or consent state. The app’s defaults use standard system backup behavior.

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

Current `@AppStorage` keys, checked 2026-12-26:

| Key | Decision |
|---|---|
| `displayUnit` | Allowed. The display unit enum above. |
| `labMode` | Allowed. Summary or Technical view only. |
| `trendsRange` | Allowed. Date-range preset only. |
| `trendsWindowDays` | Excluded. It changes the rolling-average calculation. |
| `healthContextRequested`, `healthWeightExportEnabled` | Excluded. Consent and permission state stay local. |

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
