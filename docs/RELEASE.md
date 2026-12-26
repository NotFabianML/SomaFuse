# From personal builds to review

## Personal iPhone build

Setup uses a free Xcode Personal Team. TestFlight and App Store distribution are separate release decisions.

1. Add your Apple Account in Xcode settings, connect and trust an unlocked iPhone, and enable Developer Mode. If you need the team ID, select your Personal Team under Signing & Capabilities in a scratch Xcode project and read `DEVELOPMENT_TEAM` from that project's `xcodebuild -showBuildSettings` output. [Xcode build settings](https://developer.apple.com/documentation/xcode/build-settings-reference#Development-Team)
2. Create the ignored file `Config/Signing.local.xcconfig` with your own values. The shared app target uses automatic signing and reads this file for Debug and Release.

   ```xcconfig
   DEVELOPMENT_TEAM = YOUR_TEAM_ID
   PRODUCT_BUNDLE_IDENTIFIER = com.example.replace-with-your-unique-identifier
   ```

3. Open `SomaFuse.xcodeproj`, select the shared `SomaFuse` scheme and the iPhone, then Run. The default build should open Today without Health or Bluetooth prompts. Bluetooth is requested only when you tap Weigh with scale. It is the entitlement-free foundation for the future scale workflow.
4. Personal Team provisioning profiles expire seven days from issuance. Rebuild and install over the existing app with the same team and bundle ID. Confirm the app still opens after renewal and check container continuity once storage ships. Keep profiles and signing details local. [Apple developer account overview](https://developer.apple.com/help/account/basics/about-your-developer-account/#enable-a-personal-team-in-xcode)

### HealthKit signing probe

The 2026-12-25 run showed that the default build already carries the HealthKit entitlement on a Personal Team, so no separate probe worktree was needed (see [issue #1](https://github.com/NotFabianML/SomaFuse/issues/1)).

In a disposable worktree, copy the local signing settings and choose a separate local bundle ID. Add only the HealthKit capability to the app target in Xcode. Build and run on the same iPhone. If provisioning succeeds, confirm `com.apple.developer.healthkit` is present in the signed app and allowed by the embedded profile. This probe needs no authorization request or sample access. If provisioning fails, record a redacted reason and retain the default entitlement-free build.

Record the commit, Xcode and iOS versions, launch result, profile expiry and HealthKit outcome on [issue #1](https://github.com/NotFabianML/SomaFuse/issues/1). Keep worktree changes, signed binaries, provisioning profiles and device identifiers out of Git. [Supported iOS capabilities](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) · [Configuring HealthKit](https://developer.apple.com/documentation/xcode/configuring-healthkit-access)

## Compliance baseline

Recorded 2026-12-25 against develop with the [app-store-compliance](https://github.com/mjmirza/app-store-compliance) checklist (OpenRoots Agent License 2.3, consulted only) and Apple's guidelines. Recheck before any distribution.

| Check | Status |
|---|---|
| Privacy manifest | `App/PrivacyInfo.xcprivacy` declares no tracking and no collected data. `UserDefaults` stores Health preferences and display settings under `CA92.1`. `FileManager.attributesOfItem` reads file protection inside the container, declared as File Timestamp `C617.1`. GRDB ships its own manifest in `GRDB_GRDB.bundle`. |
| Export compliance | `ITSAppUsesNonExemptEncryption = NO`. The app uses only system file protection. |
| Permission strings | `NSBluetoothAlwaysUsageDescription` is set in `Config/App.xcconfig` and localized in `App/InfoPlist.xcstrings` (English and Spanish). The prompt is untested on a device. `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription` are set the same way (English and Spanish); the Health read sheet shows the share string on the Simulator, and the write sheet and Spanish prompts are untested on a device. |
| HealthKit entitlement | `App/SomaFuse.entitlements` sets only `com.apple.developer.healthkit`, referenced by `CODE_SIGN_ENTITLEMENTS` in `Config/App.xcconfig`. No background delivery and no clinical record access. Simulator builds use ad-hoc signing; the CI form `CODE_SIGNING_ALLOWED=NO` ignores it. A Personal Team device build must include the HealthKit capability; verify at [#1](https://github.com/NotFabianML/SomaFuse/issues/1). |
| Data minimization | Weight-only use works without a profile. Height, birth date and sex are optional. The Profile JSON and CSV exports include readings. The storage API supports optional estimates and their referenced profiles in JSON. Exports go through the share sheet after a field preview and warning. |
| Backup and deletion | Health storage, temporary exports and the Apple Health queue are marked for backup exclusion. Per-reading deletion and full reset exist. No accounts, so account deletion is not applicable. |
| Health claims (1.4.1, 5.1.3) | Lab labels composition outputs “Unverified research estimate,” cites published equations and says estimates are not diagnoses. These outputs stay out of Today and Apple Health. Apple Health export defaults off and writes only confirmed scale weights after opt-in. HealthKit data is never used for advertising. |
| Privacy policy URL | Open. Publish and link the policy in the app and App Store Connect before external TestFlight review or App Store submission. The paid distribution team is also open. |
| Physical checks | Open. File protection, locked-device writes, backup exclusion, permission prompts and VoiceOver need a physical iPhone. |

Full item-by-item review with evidence and open gaps: [COMPLIANCE.md](COMPLIANCE.md).

## Accessibility audit record

2026-12-25, simulator iOS 27.3 (`SomaFuse T001`), `testAccessibilityAudit` in `Tests/SomaFuseUITests/LaunchSmokeTests.swift`. It saves one synthetic reading and runs `performAccessibilityAudit()` on Today, Trends, Lab and Profile at the default size and at `AccessibilityXXXL`.

- Passed: all four tabs at both sizes after the fixes below. No custom animations exist, so Reduce Motion has nothing to disable.
- Fixed: secondary text, section headers and footers used the system secondary color and failed or nearly failed contrast. They now use `.mutedText` (primary at 70% opacity). The default blue tint failed contrast on links and Profile buttons. `RootView` now tints with the `Color.body` green, which has light and dark variants.
- Filtered in the test, each by a named predicate: contrast of rows scrolled under the floating tab bar (the glass overlay, not the row); Dynamic Type reports on system section headers, footers and the Health toggle label at the default size only, which the XXXL pass does not repeat; text clipped reports for the wrapping Today reading row, where XXXL screenshots show full layout.
- Device only: VoiceOver audio and rotor order, Switch Control, real Dynamic Type and Reduce Transparency on an iPhone, Spanish audit pass.
- #128 fixed layout at the largest text size and improved prominent button contrast in dark mode. The full UI suite, including `performAccessibilityAudit()`, passed on a freshly erased simulator (#128).
- At the largest text size, the pinned weigh-in area covers about 30% of Today. The Trends y-axis unit touches the top tick. Reduce Transparency and VoiceOver audio could not be tested on the simulator.

## Device profiling record

2026-12-25, Xcode 27.3, iPhone 17 Pro on iOS 27.0.1, Debug build. The recording is described here; it is not kept in the repository.

- Launch: about 110–133 ms from the first process activity to the end of the initial frame (App Launch and Time Profiler templates). Re-measure on a Release build.
- CPU: low. Startup work is `AppModel.load`, `HealthStore.open` and `secureFiles`, about 2% of samples. Nothing hot.
- Leaks: not measured. The Leaks template failed twice with `Timeline modification failed -- dylibs overlap`. Retry from the Xcode GUI or on a newer iOS point release.

### Device check 2026-12-25

iPhone 17 Pro on iOS 27.0.1.

- The app icon and dark variant passed.
- Profile birth date and sex persisted.
- A barefoot weigh-in saved weight and impedance. T008 is closed.
- Trends showed readings without prompts. Chart scrubbing worked.
- Lab showed “Needs a different measurement frequency” before #109. Unverified impedance estimates can now proceed with a recorded 50 kHz assumption.
- Health export wrote nothing before #108. Recheck pending.
- The owner deferred VoiceOver, large text and Spanish device checks.

## Disclosure audit 2026-12-26

Source review for [issue #21](https://github.com/NotFabianML/SomaFuse/issues/21).

| Item | Status | Evidence file:line |
|---|---|---|
| Permission purposes | Verified in source. All three generated usage descriptions have EN and ES values. Bluetooth covers foreground weigh-ins. Health reads cover workouts and sleep, and writes cover opted-in confirmed scale weight. Device prompts remain open. | `Config/App.xcconfig:7`, `App/InfoPlist.xcstrings:16`, `Packages/Devices/Session/Sources/SomaFuseSession/CoreBluetoothScanner.swift:58`, `Packages/Devices/Health/Sources/SomaFuseHealthContext/HealthKitContextReader.swift:15`, `Packages/Devices/WeightExport/Sources/SomaFuseWeightExport/HealthKitWeightWriter.swift:81` |
| Required-reason APIs and GRDB | `CA92.1` covers Health and display defaults. `C617.1` covers in-container file metadata read for protection. No Apple-listed disk-space or system-boot-time calls found in shipped sources. The scan timer uses Swift `ContinuousClock`. Pinned GRDB 7.12.1 declares no required-reason APIs and links system SQLite. Confirm the combined report and upload validation on a Release archive. | `App/PrivacyInfo.xcprivacy:11`, `App/Health/HealthConnection.swift:27`, `App/Trends/TrendsView.swift:83`, `App/Lab/LabView.swift:12`, `App/Shared/RootView.swift:13`, `Packages/Storage/Sources/SomaFuseStorage/FileSecurity.swift:64`, `Packages/Devices/Session/Sources/SomaFuseSession/MeasurementSession.swift:28`, `Packages/Storage/Package.resolved:9`, pinned GRDB `Package.swift:65` and `GRDB/PrivacyInfo.xcprivacy:11` |
| Measured-only HealthKit writes | Verified in source. Only the confirmed scale save submits. The queue requires opt-in and a confirmed scalar weight with origin `.measured`. Retry uses that queued payload. The writer rechecks authorization and saves only body mass. | `App/Shared/HealthStore+App.swift:7`, `App/Health/HealthConnection+Export.swift:5`, `Packages/Devices/WeightExport/Sources/SomaFuseWeightExport/WeightExportPolicy.swift:35`, `Packages/Devices/WeightExport/Sources/SomaFuseWeightExport/WeightExportQueue.swift:127`, `Packages/Devices/WeightExport/Sources/SomaFuseWeightExport/HealthKitWeightWriter.swift:32` |
| SQLite, sidecars, exports and Health queue | Verified in source. Storage secures the directory, database and existing sidecars at open and migration. Export and queue directories and files use backup exclusion and `completeUnlessOpen` on device. Confirm lock behavior, recreated sidecars and backup/restore on iPhone. | `Packages/Storage/Sources/SomaFuseStorage/HealthStore.swift:37`, `Packages/Storage/Sources/SomaFuseStorage/HealthStore.swift:84`, `Packages/Storage/Sources/SomaFuseStorage/HealthStore.swift:262`, `Packages/Storage/Sources/SomaFuseStorage/FileSecurity.swift:18`, `App/Health/WeightExportFileStore.swift:28` |
| Data flows and portable export | Verified in source. App manifest declares no tracking or collected data. Health read samples are used locally for Trends. Profile previews and warns before sharing JSON or CSV readings. Temporary files are purged on dismissal and next launch, with cancellation cleanup. | `App/PrivacyInfo.xcprivacy:5`, `App/Health/HealthConnection.swift:130`, `App/Shared/AppModel.swift:37`, `App/Shared/AppModel.swift:89`, `App/Profile/ExportView.swift:23`, `Packages/Storage/Sources/SomaFuseStorage/PortableExport.swift:82` |
| GRDB MIT notice | Fixed target packaging. The repository notice matches the pinned upstream license byte for byte. Confirm the resource in the Release archive. | `Packages/Storage/Notices/GRDB-LICENSE.txt:1`, `SomaFuse.xcodeproj/project.pbxproj:192`, `docs/LICENSE-REVIEW.md:9` |
| Erase | Verified normal path. Clears the pending Health queue, removes SQLite, sidecars and temporary exports, then removes both app Health defaults. Fixed the export key being recreated during reset. Display preferences, previously saved Apple Health samples and shared copies remain. Outstanding concurrency gap below. | `App/Shared/AppModel.swift:97`, `App/Health/HealthConnection.swift:118`, `App/Health/WeightExportFileStore.swift:33`, `Packages/Devices/WeightExport/Sources/SomaFuseWeightExport/WeightExportQueue.swift:47`, `Packages/Storage/Sources/SomaFuseStorage/HealthStore.swift:104` |
| Review notes and disclosures | Updated the draft for Health prompts and Trends context, export, reset and GRDB. App Store Connect answers and submission metadata remain open. | `docs/REVIEW-NOTES.md:15`, `docs/REVIEW-NOTES.md:38`, `docs/PRIVACY.md:5`, `docs/COMPLIANCE.md:9` |

**Open gates.** Serialize erase against in-flight operations. An outstanding Health read authorization can restore the connected flag after reset, a concurrent scale save can submit after queue clearing, and HealthKit can finish a write already handed to it. Verify bilingual prompts and denial, Health writes and deletes, share-sheet handoff, device file protection and backup behavior on iPhone. Confirm the archived manifests and notice, publish and link the policy, and resolve the distribution team, bundle ID, support URL, App Privacy, age rating, review submission and license decisions in [COMPLIANCE.md](COMPLIANCE.md).

**Validation.** Checked the catalog and generated plist settings, manifest and project syntax, pinned license bytes, and reset ordering. SwiftPM’s sandbox blocked the host suites and CoreSimulator was unavailable. The escalation requests failed. A fresh build, simulator suite, archive and physical checks remain open. [Apple required-reason API list](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)

## 0.1.0 release record

Released 2026-12-26 as a personal alpha.

- Simulator UI suite passed 8 of 8 checks. [Validation guide](specs/001-personal-alpha/quickstart.md)
- The 2026-12-26 device log confirms Lab Summary, Technical and history detail, Apple Health connection and weight export, largest text size on Today, and VoiceOver on Today and Trends. [Device log](specs/001-personal-alpha/tasks.md#device-check-2026-12-26)
- The 2026-12-26 release check also reports successful Apple Health revocation and backup restore, with no leaks detected in Instruments. The earlier device log still lists these checks as open.

Open gates include confirming real workout and short-sleep markers, refreshing Trends after Health samples are deleted, testing bilingual permission prompts and denial, and checking file protection on a locked device. Independent DXA validation and verification of the Kushner and Sun total body water equations are pending. Personal Team signing expires on 2027-01-01. A paid team is required for iCloud. Release archive and distribution checks remain open. [Compliance checklist](COMPLIANCE.md)

## For every release candidate

- [ ] Verify clean build and tests, iOS 26 minimum, current supported SDK and a physical iPhone. Target test configuration is iPhone 17 Pro on iOS 27.0.1.
- [ ] Test English and Spanish permission prompts, VoiceOver, large text, reduced transparency, offline launch, Bluetooth interruption and denied Health access.
- [ ] Audit dependencies, data flows, backup exclusions, permission purposes, privacy manifests, required reason APIs, export and deletion behavior. Review notices and signing.
- [ ] Recheck [Apple guidelines](https://developer.apple.com/app-store/review/guidelines/) including 1.4, 5.1 and 5.1.3. Supply evidence for accuracy claims. Review human research restrictions before involving participants.
- [x] Consider [mjmirza/app-store-compliance](https://github.com/mjmirza/app-store-compliance) as an optional audit skill (baseline recorded above and in COMPLIANCE.md). Review code and hooks before use. Compare findings against current Apple requirements.
- [ ] Before distribution, verify program membership, license compatibility, support and privacy URLs, App Privacy answers, screenshots with synthetic data, hardware review instructions and demo access. Resolve or document each finding. No approval guarantee.

[Apple account guide](https://developer.apple.com/help/account/basics/about-your-developer-account/) · [Provisioning capabilities](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) · [HealthKit setup](https://developer.apple.com/documentation/Xcode/configuring-healthkit-access)

## 0.2.0 release record

- Date: 2026-12-26. Source: develop at 5c2b421 plus this release note.
- Full UI suite: 13 of 13 tests pass on an erased iPhone 17 Pro simulator, iOS 27.3, in 10 min 49 s.
- Release build: no `SOMAFUSE_FAKE` or `SOMAFUSE_LOG_FRAMES` strings. It bundles the watch app, GRDB and xiaomi_mi_scale notices and the privacy manifest. Size 11 MB.
- Not run: physical device checks for reminders, the Health read prompt for active energy and resting heart rate, and the watch app on real hardware. iPhone-to-watch delivery is unverified on the simulator.

## 0.3.0 release record

- Date: 2026-12-26. Source: develop at 80bb8ff plus this release note.
- Full UI suite: 13 of 13 tests pass on an erased iPhone 17 Pro simulator, iOS 27.3, in 10 minutes.
- Release build: no `SOMAFUSE_FAKE` strings. It bundles the watch app with its `SomaFuseWatchWidget` extension. Size 11 MB.
- Not run: physical checks for the watch, the complication, App Group provisioning, reminders and the Health read prompt.

## 0.3.1 release record

- Date: 2026-12-26. Source: develop at f512385. This is a patch for the V2 review findings (#180, #181).
- UI tests: all 13 passed on the #181 branch before #180 merged. On integrated develop, ProfileUITests and the fake-scale weigh-in passed. Package tests for Science, WatchSync and Health passed.
- Not run: physical device checks.

## 0.3.2 release record

- Date: 2026-12-26. Fixes `Config/Project.xcconfig`, which a scripted version bump in the 0.3.1 release commit emptied. 0.3.1 does not build.
- Verified: the app builds and the fake-scale weigh-in UI test passes on the simulator.

## 0.4.0 release record

- Date: 2026-12-26. Source: develop after #194. Includes #186, #190, #191, #193 and #194.
- UI tests: #193 and #194 each passed all 14 UI tests on the simulator before merging. The release commit was built, and the fake-scale weigh-in test passed on it.
- Not run: physical device checks.

## 0.5.0 release record

- Date: 2026-12-26. Source: develop. Includes #199 to #215.
- UI tests: CaptureUITests (6), LabUITests (4) and the accessibility audit passed on the simulator for each merged PR. Health package tests (16) and Science tests passed.
- Device: the owner checked swipe-delete on an iPhone, with no crash. The new Health metrics have not been checked with real data.
