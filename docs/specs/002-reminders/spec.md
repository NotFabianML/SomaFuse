# Weigh-in reminders · feature 002 (V2)

Implemented, device delivery unverified · Part of [#22](https://github.com/NotFabianML/SomaFuse/issues/22) · Approved for spec by the [V2 evaluation](../../ROADMAP.md#v2-evaluation-watch-companion-and-widgets-t022). Built in [#150](https://github.com/NotFabianML/SomaFuse/issues/150). Does not change [feature 001](../001-personal-alpha/spec.md).

## User stories and independent acceptance tests

### US1 · Opt in to a weekly reminder (P1)

FR01. A user can turn on a weekly weigh-in reminder in Profile. It is off by default. Turning it on requests notification permission at that moment, never at launch. Given permission granted, one weekly local notification is scheduled. Given permission denied, the toggle stays off and shows a short explanation with a link to system Settings.

### US2 · Choose the schedule (P1)

FR02. A user can pick one weekday and one time of day. Defaults are Monday 08:00 when first enabled. Changing either replaces the single pending request, never adds a second. The choice persists across relaunch.

### US3 · Text never contains values (P1)

FR03. Title and body are fixed localized strings with no weight, estimate, trend, name or date. English: "Time to weigh in". Spanish: "Hora de pesarte". No subtitle, attachment, user info, badge or sound beyond the system default. Text does not vary with stored data.

### US4 · Survive permission and clock changes (P2)

FR04. On launch and on foreground, the app compares the preference with the system authorization status. If permission was revoked, the toggle shows off with the Settings explanation and no request stays pending. If the time zone or daylight saving offset changes, the reminder keeps the chosen wall-clock time in the new zone. The app reschedules on launch and on foreground, and on `NSSystemTimeZoneDidChange`.

### US5 · Turn off and erase (P1)

FR05. Turning the toggle off removes the pending request. Erase all data removes the pending request, clears the preference and returns the toggle to off. After erase and relaunch no reminder is pending and nothing is stored.

## Requirements

- R01. Local notifications only. No remote push, no server, no account.
- R02. No badge. No background modes. No new entitlement. Works on a Personal Team.
- R03. Preference holds only enabled flag, weekday and time. Stored in `UserDefaults`, never in the health store, observations or exports.
- R04. Notification content is identical whether or not readings exist. No tap action beyond opening the app.
- R05. English and Spanish strings ship together. Controls support Dynamic Type, VoiceOver labels and reduced motion.
- R06. Permission is requested only on toggle-on, with a purpose shown first in Profile.

## Edge cases

- Permission provisional or time-sensitive status: treat as not authorized for alert, keep toggle off.
- Settings change while app is suspended: next foreground reconciles.
- Nonexistent local time on the DST spring-forward day: the system delivers at the next valid instant. Accept and document.
- Reinstall: `UserDefaults` is cleared with the app, and pending requests are removed with it.

## Success criteria

- SC01. Trigger components match the chosen weekday, hour and minute for fixed calendars and time zones, including a DST change.
- SC02. Zero notifications with values, a badge or a background mode, verified by tests and by the Info.plist.
- SC03. Denied and revoked permission leave the toggle off with nothing pending.
- SC04. Toggle off and erase-all leave zero pending requests.
- SC05. Both locales and both appearances pass the UI test.

## Strings

| Key | English | Español |
|---|---|---|
| `reminder.toggle` | Weekly weigh-in reminder | Recordatorio semanal de pesaje |
| `reminder.day` | Day | Día |
| `reminder.time` | Time | Hora |
| `reminder.purpose` | A notification that says it is time to weigh in. It never shows your readings. | Una notificación que avisa que es hora de pesarte. Nunca muestra tus mediciones. |
| `reminder.denied` | Notifications are off for SomaFuse. Turn them on in Settings to use reminders. | Las notificaciones están desactivadas para SomaFuse. Actívalas en Ajustes para usar recordatorios. |
| `reminder.openSettings` | Open Settings | Abrir Ajustes |
| `reminder.notification.title` | Time to weigh in | Hora de pesarte |
| `reminder.notification.body` | Open SomaFuse when you are ready. | Abre SomaFuse cuando quieras. |

Body text must stay value-free. Review any wording change against FR03.

Out of scope: widgets, Live Activities, watchOS, daily or custom repeats, snooze actions, adherence statistics, and remote delivery.
