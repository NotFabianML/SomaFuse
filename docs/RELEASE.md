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
| Privacy manifest | `App/PrivacyInfo.xcprivacy` declares no tracking and no collected data. `UserDefaults` holds only the Health opt-in preferences, declared as `CA92.1`. `FileManager.attributesOfItem` reads file protection inside the container, declared as File Timestamp `C617.1`. GRDB ships its own manifest in `GRDB_GRDB.bundle`. |
| Export compliance | `ITSAppUsesNonExemptEncryption = NO`. The app uses only system file protection. |
| Permission strings | `NSBluetoothAlwaysUsageDescription` is set in `Config/App.xcconfig` and localized in `App/InfoPlist.xcstrings` (English and Spanish). The prompt is untested on a device. `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription` are set the same way (English and Spanish); the Health read sheet shows the share string on the Simulator, and the write sheet and Spanish prompts are untested on a device. |
| HealthKit entitlement | `App/SomaFuse.entitlements` sets only `com.apple.developer.healthkit`, referenced by `CODE_SIGN_ENTITLEMENTS` in `Config/App.xcconfig`. No background delivery and no clinical record access. Simulator builds use ad-hoc signing; the CI form `CODE_SIGNING_ALLOWED=NO` ignores it. A Personal Team device build must include the HealthKit capability; verify at [#1](https://github.com/NotFabianML/SomaFuse/issues/1). |
| Data minimization | Weight-only use works without a profile. Height, birth date and sex are optional. JSON v1 can include profile fields. CSV v1 omits birth date and sex. Exports go through the share sheet after a field preview and warning. |
| Backup and deletion | Health storage and exports are excluded from backup. Per-reading deletion and full reset exist. No accounts, so account deletion is not applicable. |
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

## For every release candidate

- [ ] Verify clean build and tests, iOS 26 minimum, current supported SDK and a physical iPhone. Target test configuration is iPhone 17 Pro on iOS 27.0.1.
- [ ] Test English and Spanish permission prompts, VoiceOver, large text, reduced transparency, offline launch, Bluetooth interruption and denied Health access.
- [ ] Audit dependencies, data flows, backup exclusions, permission purposes, privacy manifests, required reason APIs, export and deletion behavior. Review notices and signing.
- [ ] Recheck [Apple guidelines](https://developer.apple.com/app-store/review/guidelines/) including 1.4, 5.1 and 5.1.3. Supply evidence for accuracy claims. Review human research restrictions before involving participants.
- [x] Consider [mjmirza/app-store-compliance](https://github.com/mjmirza/app-store-compliance) as an optional audit skill (baseline recorded above and in COMPLIANCE.md). Review code and hooks before use. Compare findings against current Apple requirements.
- [ ] Before distribution, verify program membership, license compatibility, support and privacy URLs, App Privacy answers, screenshots with synthetic data, hardware review instructions and demo access. Resolve or document each finding. No approval guarantee.

[Apple account guide](https://developer.apple.com/help/account/basics/about-your-developer-account/) · [Provisioning capabilities](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) · [HealthKit setup](https://developer.apple.com/documentation/Xcode/configuring-healthkit-access)
