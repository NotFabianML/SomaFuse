# Implementation plan · weigh-in reminders

[Specification](spec.md) · [Tasks](tasks.md) · [Quickstart](quickstart.md) · [Constitution](../../../.specify/memory/constitution.md)

V2. Do not start until [#21](https://github.com/NotFabianML/SomaFuse/issues/21) closes. Branch per task from `develop`, for example `feature/t022-r1-trigger`.

## Technical context

Swift 6, SwiftUI, `UserNotifications`. No new package dependency, entitlement or background mode. See [architecture](../../ARCHITECTURE.md).

## Design

- **Scheduling.** One `UNNotificationRequest` with a fixed identifier `somafuse.weighin.weekly` and a `UNCalendarNotificationTrigger(dateMatching:repeats: true)`. Components: `weekday`, `hour`, `minute` only, with `calendar` and `timeZone` set on the `DateComponents`. Adding a request with the same identifier replaces the old one.
- **Content.** `UNMutableNotificationContent` with localized title and body from the string catalog. No `badge`, `userInfo`, `subtitle`, attachments or custom sound.
- **Boundary.** A small `ReminderScheduler` protocol (`schedule`, `cancel`, `authorizationStatus`, `requestAuthorization`) with a `UNUserNotificationCenter` implementation and a fake for tests. A pure `ReminderTrigger.components(weekday:hour:minute:calendar:timeZone:)` builds the components. Neither imports SwiftUI nor touches the health store.
- **Preference.** `UserDefaults` keys `reminder.enabled`, `reminder.weekday`, `reminder.minuteOfDay`. Not health data, so it follows the existing non-health flag pattern (Health connected flag, export toggle). Never written to the store, exports or logs.
- **Reconcile.** On launch, on scene active and on `NSSystemTimeZoneDidChange`: read authorization. If not authorized, set enabled false and cancel. If enabled, reschedule with the current calendar and zone.
- **Erase.** `AppModel.eraseAll()` cancels the request and removes the keys, after the store erase and in the same place that resets the export toggle.
- **Privacy docs.** Add a reminders status paragraph to [PRIVACY.md](../../PRIVACY.md) with the implementation task.

## Files to touch

- `App/Reminders/ReminderScheduler.swift`, `ReminderTrigger.swift`, `ReminderPreference.swift` (new)
- `App/Profile/ProfileView.swift` (toggle, day and time pickers, denied note)
- `App/Shared/AppModel.swift` (reconcile and erase hook)
- `App/Localizable.xcstrings` (EN and ES keys from [spec](spec.md#strings))
- `Tests/SomaFuseUITests/` (reminder toggle test), unit target for trigger tests
- `docs/PRIVACY.md`, `docs/RELEASE.md` (permission string review)

## Testing

- **Unit, trigger components.** Inject a `Calendar` and `TimeZone`. Check weekday, hour, minute for Monday 08:00 in `America/Costa_Rica`, `Europe/Madrid` and `America/New_York`. Check that a zone change and a DST transition keep wall-clock time and recompute the next fire date. Check that no date, year or value field is set.
- **Unit, scheduler with fake.** Toggle on grants then one request. Change schedule replaces it. Denied leaves none and enabled false. Revoked on reconcile cancels. Off cancels. Erase cancels and clears keys. Content has no badge and no `userInfo`, and equals the localized constants regardless of stored readings.
- **UI, simulator.** Launch with permission denied (reset with `xcrun simctl privacy $SIMULATOR_UDID reset notifications`, then deny at the prompt, or a launch argument that injects a denied fake). Toggle on, expect it off and the denied note. Run in English and Spanish. See [quickstart](quickstart.md).
- **Not testable on simulator.** Actual delivery on a locked device, Focus and notification summary behavior. Record as skipped device checks.

## Constitution check

| Principle | Evidence |
|---|---|
| Control | Opt-in, off by default, permission at point of use, off and erase tests |
| Evidence | No calculation change. Evidence not applicable |
| Boundaries | Scheduler protocol, no SwiftUI or storage in trigger logic |
| Equal access | EN and ES together, VoiceOver and Dynamic Type check |
| Reproducibility | Injected calendar and zone tests, linked task, privacy review |
