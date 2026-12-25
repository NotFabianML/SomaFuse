# App Review notes (draft)

Draft for the owner. Not submitted. It describes the current `develop` build. Recheck every answer against [Apple's guidelines](https://developer.apple.com/app-store/review/guidelines/) and the App Store Connect forms before submission. Nothing here guarantees approval. No physical device test has been run for these notes.

## Owner decisions

- [ ] **Contact email.** Fill `<contact email>` in [PRIVACY-POLICY.md](PRIVACY-POLICY.md) and in the review contact fields.
- [ ] **Support URL.** None exists yet. App Store Connect needs one.
- [ ] **Privacy policy URL.** Host [PRIVACY-POLICY.md](PRIVACY-POLICY.md) and set the effective date. The app has no policy link yet.
- [ ] **Licence fit.** `LICENSE.md` is PolyForm Noncommercial 1.0.0. Decide whether App Store distribution fits it. Take legal advice. See [LICENSE-REVIEW.md](LICENSE-REVIEW.md).
- [ ] **Bundle identifier and paid team.** The default bundle ID is a placeholder. Distribution needs a paid Apple Developer Program team.
- [ ] **Confirm the answers below** in App Store Connect when the app record exists.

## Notes for Review (paste-ready draft)

SomaFuse records body weight from a Bluetooth smart scale. It shows the readings over time. All data stays on the iPhone. The app has no accounts, no network access, no analytics and no ads.

SomaFuse is not a medical device. It does not diagnose, treat or screen for any condition. The Lab tab shows estimates from published formulas. It labels each estimate with its model, version, inputs and evidence status. It states that estimates are not diagnoses. It refuses models that are not validated.

You do not need the scale to review the app. See the path below.

### Reviewer path without the scale

1. Open the app. Today opens first. No permission prompt appears at launch.
2. Tap Enter weight manually. Enter a weight, for example 70, and save. The reading appears in Today.
3. Add two more readings on later saves. The history list fills.
4. Open Trends. Dots show your saved readings. A dashed line shows the 7-day average once three readings exist.
5. Open Lab. It lists estimates and the scale outputs the vendor advertises. Each row shows its status, for example "Not validated for use in SomaFuse yet." The disclaimer is at the top.
6. Open Profile. Add an optional height.
7. In Your data, tap Export JSON or Export CSV. Read the included fields and the warning. Tap Create export, then Share export. Nothing is sent until you choose a destination.
8. In Profile, tap Erase all local data and confirm. The readings and the profile are removed.
9. To delete one reading, swipe it in Today or long-press it, then confirm.

### Bluetooth

- The app asks for Bluetooth only when you tap Weigh with scale. It scans only while that screen is open, in the foreground.
- To test absence of the scale, tap Weigh with scale with no scale nearby. The app shows "No reading arrived. Try again, or enter your weight manually."
- To test Bluetooth off, turn Bluetooth off in Settings, then tap Weigh with scale. The app shows "Bluetooth is turned off. Turn it on, or enter your weight manually."
- To test denial, refuse the Bluetooth prompt. The app shows "Bluetooth is off for SomaFuse. Allow it in Settings, or enter your weight manually."
- The app stores no device identifiers. A scale reading is saved only after the user confirms it is theirs.

### Apple Health

- Apple Health is optional. The app works fully without it.
- No Health prompt appears until you tap Connect Apple Health in Profile.
- Read access is limited to workouts and sleep. SomaFuse uses it only to flag readings that follow a workout. It keeps no copy.
- Write access is limited to body weight. The toggle Save scale weights to Apple Health is off by default. Only scale readings the user confirmed are saved. Manual readings are never saved.
- The app does not use Health data for advertising. It does not share it. It does not store it in iCloud.
- If you deny access, the app shows a plain message and keeps working.

### Non-diagnostic positioning

| Guideline | How the app meets it |
|---|---|
| 1.4.1 Physical harm, medical apps | The app makes no diagnosis, treatment or screening claim. Lab says "Estimates are not diagnoses, and no model is ranked as more accurate." Vendor-only values say "A vendor comparison, not a body composition measure." Each estimate shows model, version, inputs and evidence status. Unvalidated models show "Not validated for use in SomaFuse yet." and are not computed. |
| 5.1.3 Health and health research | Health data is not used for advertising or data mining. It is not shared with third parties. It is not stored in iCloud. Manual or estimated data is not written to Apple Health. Only confirmed scale weights are written, and only after opt-in. |

Evidence for the formulas is listed in `docs/RESEARCH.md` and in the in-app registry. Supply it if Review asks.

## Age-rating questionnaire (suggested answers)

Apple changes this questionnaire. Match each question to the current form. Answer honestly and revise if the app changes.

| Topic | Suggested answer | Why |
|---|---|---|
| Cartoon or fantasy violence | None | No such content. |
| Realistic violence | None | No such content. |
| Sexual content or nudity | None | No such content. |
| Profanity or crude humour | None | No such content. |
| Horror or fear themes | None | No such content. |
| Alcohol, tobacco or drug use | None | No such content. |
| Simulated gambling, contests | None | No such features. |
| Medical or treatment information | None, or infrequent if the form has no lower option. Decide at submission | The app shows body weight and labelled estimates. It gives no medical advice or treatment information. Select the closest honest answer. |
| Health or wellness topics | Yes, if the form asks | The app records body weight. It does not give health advice. |
| Unrestricted web access | No | The app has no web view and no network code. |
| User-generated content | No | No content is shared between users. |
| Messaging, chat or social features | No | None exist. |
| In-app purchases or ads | No | None exist. |
| Parental controls, age assurance | No | None exist. |

Expected result: a low age rating. Confirm the final rating that App Store Connect calculates.

## App Privacy label

Suggested answer: **Data Not Collected.**

Reasoning:

- Apple counts data as collected when it leaves the device in a way the developer or partners can access for longer than needed to serve the request. SomaFuse sends no data off the device.
- The code has no networking, no accounts and no analytics. The only third-party package is GRDB, a local database library.
- `App/PrivacyInfo.xcprivacy` declares no tracking, no tracking domains and no collected data types.
- Apple Health reads stay on the device. Writes go to the user's own Health store.
- Export is user-initiated through the share sheet. The developer never receives the file.

Revisit this answer if the app adds any network call, analytics, crash reporting, account or SDK. Verify that the GRDB privacy manifest passes upload validation. This is not yet checked.

## Other items for the submission

- Export compliance: `ITSAppUsesNonExemptEncryption` is `NO`. The app uses only system file protection.
- Screenshots must use synthetic data and must not make medical claims.
- Metadata must avoid disease, diagnosis, treatment and "health score" wording.
- Physical checks stay open: permission prompts in English and Spanish, VoiceOver, Dynamic Type, file protection, backup exclusion, and the real scale. See [RELEASE.md](RELEASE.md) and [COMPLIANCE.md](COMPLIANCE.md).
