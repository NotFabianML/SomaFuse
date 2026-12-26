# Watch app · feature 004 (V2)

> Superseded by [#204](https://github.com/NotFabianML/SomaFuse/issues/204): the watch app, complication and face weight were removed. Kept for history.

Status: US1 built in 0.2.0, US2 days-only complication built ([#165](https://github.com/NotFabianML/SomaFuse/issues/165)) · Part of [#22](https://github.com/NotFabianML/SomaFuse/issues/22) · [V2 evaluation](../../ROADMAP.md#v2-evaluation-watch-companion-and-widgets-t022) · [Privacy design](../../PRIVACY.md).

US1 (glance and phone opt-in) was built on the simulator. US3 needs no code. WatchConnectivity delivery between simulators and physical signing, installation and pairing (SC05) are unverified.

US2 adds the `SomaFuseWatchWidget` WidgetKit extension embedded in the watch app. It supports circular, rectangular and inline accessory families. Circular and inline show only the day count. The rectangular family also shows the latest weight in the display unit only while the face opt-in is on. The watch app shares the last weigh-in date with the extension, plus the weight and unit while the face opt-in is on, through the App Group `group.<watch app bundle id>`, which `Config/Watch.xcconfig` and `Config/WatchWidget.xcconfig` derive from the bundle id. Clearing the summary removes the date and reloads timelines. The "Show weight on watch face" toggle lives in the watch app, defaults off and is stored in the App Group. Turning it off removes the shared weight, and a clear context removes the weight and resets the opt-in. App Groups on a free Personal Team still need checking on a device.

Simulator delivery check, 2026-12-26, iOS 27.3 and watchOS 27.3 pair recreated with `simctl pair` and `pair_activate`: the pair reports active and connected and the iPhone `wcd` logs `isPaired: YES`, but it fails `fetchInstalledApplicationsForPairedDevice due to NSXPCConnectionInvalid` because `com.apple.appconduitd.device-connection` is missing. The embedded watch app never auto-installs. Installed directly, the watch `wcd` logs `Failed to get applicationInfo for client with communicationID org.example.SomaFuse.watchkitapp`, so no context arrives. Delivery stays open for a physical pair.

The iPhone is the only source of truth. The watch displays a copy of the latest weigh-in summary.

## User stories and independent acceptance tests

### US1 · Glance at the latest weigh-in (P1)

FR01. “Show on Apple Watch” in iPhone Profile defaults off. After opt-in, the iPhone shares the latest confirmed weight, its date and the previous confirmed weight through WatchConnectivity `applicationContext`. The watch shows the latest weight and the signed change in the iPhone's display unit. With one reading, it shows the weight and date and omits the change. With no readings, it shows an empty state.

Given a fresh install and two synthetic readings of 72 kg and 71 kg on successive days, verify that the watch receives no weights before opt-in. Turn sharing on and verify 71 kg, the later date and −1 kg. Repeat with one reading and with no readings to check both missing-data states.

FR02. Turning sharing off or erasing all data replaces the last context with a clear state. When the watch receives that state, it clears its copy and complication data and resets the face opt-in. Erase also turns sharing off. A canceled erase leaves sharing and the copy intact.

Given a paired watch with a synthetic summary, turn sharing off and verify that the summary and complication clear. Repeat with Erase all data. Repeat with the watch offline during erase and verify clearing on reconnection. Cancel an erase in a separate run and verify that the summary still appears.

### US2 · See days since the last weigh-in (P2)

FR03. The default complication shows days since the last weigh-in and opens SomaFuse when tapped. Count local calendar days and show zero on the day of the reading. Show a placeholder when there is no shared date. Weight appears on the watch face only when sharing is on and the user separately opts in to face weight. That opt-in defaults off. Turning it off restores the days-only complication.

Given a shared synthetic reading dated two local calendar days ago, verify that the complication shows two days and no weight. Tap it and verify that it opens SomaFuse. Enable the separate face opt-in and verify that weight can appear. Disable it and verify that the face returns to days only. Clear the shared date and verify the placeholder.

### US3 · Get the existing weigh-in nudge (P3)

FR04. The system forwards the [feature 002](../002-reminders/spec.md) reminder automatically when the user's notification settings allow it. The reminder stays value-free. This story adds no code, notification request or permission prompt.

Given feature 002 enabled, run its reminder on a paired setup with forwarding allowed. Verify the same localized title and body on the watch. Repeat with forwarding disabled and verify that the watch shows no reminder. Confirm delivery on a physical pair if the simulator cannot forward it.

## Requirements

- R01. Embed a watchOS companion target in the iOS app. Use only required entitlements. The watch target has no HealthKit capability and makes no HealthKit requests. Aim to support Personal Team builds. Verify signing, installation and pairing on a physical iPhone and Apple Watch.
- R02. A data context contains only the latest weight in kg, its date, the previous weight in kg when available, the display unit and a schema version. A clear context carries no reading fields. Keep the face opt-in on the watch and out of the payload.
- R03. Keep at most one summary on the watch. Protect any stored copy and exclude it from backup. Replace the summary from the current iPhone context. The watch does not edit or send back readings.
- R04. English and Spanish ship together. Localize dates, numbers, units and day counts. Support Dynamic Type, VoiceOver and reduced motion. VoiceOver reads the weight, date and signed change in a clear order.
- R05. Display confirmed weight only. Keep estimates out of the watch in V2.

## Edge cases

- Phone unreachable: show the last valid summary with its reading date and a connection message when the phone is known to be unavailable. Show the empty state if no summary has arrived. Refresh when the current context arrives.
- Stale context: the current context replaces any older snapshot. An older snapshot must never restore cleared data. Discard invalid or unsupported contexts and show unavailable. An old reading date alone does not make the context stale.
- Erase while the watch is offline: clear the iPhone immediately. The offline watch can retain its last copy until it receives the clear context. Keep the clear pending for delivery and discard the cached summary and complication data on receipt.
- Unit change: send the current context with the new unit even when the reading date stays the same. Convert both weight and change from kg to the new unit using the iPhone's display rules.

## Success criteria

- SC01. On a watch simulator paired with an iPhone simulator, use synthetic readings to verify opt-in, missing inputs, signed change and unit updates.
- SC02. On the simulator pair, verify clearing after opt-out or erase, including offline erase and reconnection. Verify that stale snapshots cannot restore cleared data. Inspect the context for the five allowed data fields.
- SC03. Verify the days-only default, the face opt-in, the placeholder and tap-through on the watch simulator. Verify reminder forwarding with system settings on and off where supported. Record any physical delivery checks still open.
- SC04. Check both locales, large text, VoiceOver labels and reduced motion on the simulator. Verify VoiceOver output on a device where needed.
- SC05. Record Personal Team signing, installation and pairing results separately from simulator results.

## Strings

| Key | English | Español |
|---|---|---|
| `watch.share.toggle` | Show on Apple Watch | Mostrar en el Apple Watch |
| `watch.share.purpose` | Share your latest weigh-in and weight change with your Apple Watch. | Comparte tu último pesaje y el cambio de peso con tu Apple Watch. |
| `watch.glance.latest` | Latest weigh-in | Último pesaje |
| `watch.glance.change` | Change since last weigh-in | Cambio desde el pesaje anterior |
| `watch.glance.empty` | No shared weigh-ins | No hay pesajes compartidos |
| `watch.glance.unavailable` | Weigh-in unavailable | Pesaje no disponible |
| `watch.glance.phoneUnavailable` | iPhone unavailable | iPhone no disponible |
| `watch.complication.days` | %d day / %d days since last weigh-in | %d día / %d días desde el último pesaje |
| `watch.complication.showWeight` | Show weight on watch face | Mostrar el peso en la esfera |

The forwarded reminder reuses the strings from feature 002.

## Not in scope

Watch HealthKit, watch weigh-in capture, editing, history, estimates, iPhone widgets, Live Activities and new reminder behavior.
