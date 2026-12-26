# App Review notes (draft)

Draft for the owner. Not submitted. It describes the current `develop` build. Recheck every answer against [Apple's guidelines](https://developer.apple.com/app-store/review/guidelines/) and the App Store Connect forms before submission. Nothing here guarantees approval. No physical device test has been run for these notes.

## Owner decisions

- [ ] **Contact email.** Fill `<contact email>` in [PRIVACY-POLICY.md](PRIVACY-POLICY.md) and in the review contact fields.
- [ ] **Support URL.** Add it in App Store Connect.
- [ ] **Scale demo video.** Provide a video using synthetic data if App Review requests one.
- [ ] **Privacy policy URL.** Host [PRIVACY-POLICY.md](PRIVACY-POLICY.md) and set the effective date. The app has no policy link yet.
- [ ] **Licence fit.** `LICENSE.md` is PolyForm Noncommercial 1.0.0. Decide whether App Store distribution fits it. Take legal advice. See [LICENSE-REVIEW.md](LICENSE-REVIEW.md).
- [ ] **Bundle identifier and paid team.** The default bundle ID is a placeholder. Distribution needs a paid Apple Developer Program team.
- [ ] **Confirm the answers below** in App Store Connect when the app record exists.

## Notes for Review (paste-ready draft)

SomaFuse has no account, network access or tracking.

- **Today** shows weight and BMI. Add a manual reading or tap Weigh with scale. The Mi Body Composition Scale 2 sends readings through Bluetooth advertisements. No pairing is needed.
- **Trends** shows weight over time and a configurable rolling average. Workout and short-sleep flags appear when matching Apple Health samples are available after connection.
- **Lab** shows verified BMI and research estimates based on published equations. Lab labels each estimate “Unverified research estimate” and shows its citation. The estimates cover fat-free mass, fat mass, fat percentage, body water, skeletal muscle, resting energy and BMI 22 reference weight. These estimates are not diagnoses.
- **Profile** lets you set units and optionally enter height, birth date and sex. Connect Apple Health here to allow workout and sleep reads. A separate opt-in lets SomaFuse write confirmed scale weights to Apple Health. Profile also offers JSON and CSV export and an option to erase all local data.

### Reviewer path without the scale

1. Open Today and tap “Add a manual reading.” Save a sample weight.
2. Open Profile and enter a sample height, birth date and sex.
3. Open Lab to see BMI. Impedance-based estimates explain that they need a scale reading.

### Bluetooth

- The app asks for Bluetooth only when you tap Weigh with scale. It scans only while that screen is open, in the foreground.
- To test absence of the scale, tap Weigh with scale with no scale nearby. The app shows "No reading arrived. Try again, or enter your weight manually."
- To test Bluetooth off, turn Bluetooth off in Settings, then tap Weigh with scale. The app shows "Bluetooth is turned off. Turn it on, or enter your weight manually."
- To test denial, refuse the Bluetooth prompt. The app shows "Bluetooth is off for SomaFuse. Allow it in Settings, or enter your weight manually."
- The app stores no device identifiers. A scale reading is saved only after the user confirms it is theirs.

### Apple Health

- Apple Health is optional. The app works fully without it.
- Tap Connect Apple Health in Profile to request read access. The separate weight-saving toggle requests write access.
- Read access is limited to workouts and sleep. Trends flags readings after a workout or a short night of sleep when it has matching samples.
- Write access is limited to body weight. The toggle Save scale weights to Apple Health is off by default. Only scale readings the user confirmed are saved. Manual readings are never saved.
- The app does not use Health data for advertising. It does not share it. It does not store it in iCloud.
- SomaFuse keeps working if you decline access. Declining write access leaves weight saving off. When read samples are unavailable, Trends omits the corresponding flags.

### File export and local reset

Profile exports readings as JSON or CSV after a field preview and sharing warning. Erase all local data removes stored readings, profiles, estimates, temporary exports and pending Health writes and deletes. It clears SomaFuse’s Health preferences. Weights already saved to Apple Health and copies already shared remain under the user’s control.

### Non-diagnostic positioning

For T025, Lab will label stock-compatible values as estimates and make no medical claims.

| Guideline | How the app meets it |
|---|---|
| 1.4.1 Physical harm, medical apps | SomaFuse makes no diagnosis, treatment or screening claim. Lab shows citations and labels each research estimate “Unverified research estimate.” |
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

- Apple counts data as collected when it leaves the device in a way the developer or partners can access for longer than needed to serve the request. SomaFuse does not send data to the developer or its partners.
- The code has no networking, no accounts and no analytics. GRDB 7.12.1 is the only third-party package. It uses system SQLite and its MIT notice is included in the app bundle.
- `App/PrivacyInfo.xcprivacy` declares no tracking, no tracking domains and no collected data types.
- Apple Health reads stay on the device. Writes go to the user's own Health store.
- Export is user-initiated through the share sheet. The developer never receives the file.

Revisit this answer if the app adds any network call, analytics, crash reporting, account or SDK. Verify that the GRDB privacy manifest passes upload validation. This is not yet checked.

## Other items for the submission

- Export compliance: `ITSAppUsesNonExemptEncryption` is `NO`. The app uses only system file protection.
- Screenshots must use synthetic data and must not make medical claims.
- Metadata must avoid disease, diagnosis, treatment and "health score" wording.
- Physical checks stay open: permission prompts in English and Spanish, VoiceOver, Dynamic Type, file protection, backup exclusion, and the real scale. See [RELEASE.md](RELEASE.md) and [COMPLIANCE.md](COMPLIANCE.md).
