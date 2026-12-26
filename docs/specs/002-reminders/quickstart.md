# Acceptance runbook · weigh-in reminders

V2. Applies after the tasks in [tasks.md](tasks.md) land. Set `DEVELOPER_DIR` to the full Xcode directory and `SIMULATOR_UDID` to an available simulator, as in the [001 runbook](../001-personal-alpha/quickstart.md#t001-local-build).

## Automated

```sh
xcodebuild test -project SomaFuse.xcodeproj -scheme SomaFuse \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" -parallel-testing-enabled NO
```

Unit tests check trigger components with an injected calendar and time zone, and the fake scheduler. The UI test toggles the reminder with notification permission denied and expects the toggle off with the denied note, in English and Spanish.

## Manual, simulator

1. Reset permission: `xcrun simctl privacy $SIMULATOR_UDID reset notifications`, then erase the app.
2. Open Profile. Confirm the reminder is off. No prompt appeared at launch.
3. Turn it on and tap Don't Allow. Confirm the toggle returns to off and the denied note shows.
4. Open Settings from the note, allow notifications, return. Turn on, pick a day and time a few minutes ahead.
5. Background the app. Confirm the banner reads only "Time to weigh in" (Spanish: "Hora de pesarte"), with no badge and no values.
6. Turn the toggle off. Confirm nothing arrives.
7. Turn on again, then Erase all data. Relaunch. Confirm the toggle is off and nothing arrives.
8. Revoke notifications in Settings while the reminder is on. Return. Confirm the toggle is off.
9. Change the simulator time zone (Settings, General, Date & Time). Confirm the reminder keeps the chosen local time.

## Not run on simulator

Locked-device delivery, Focus and notification summary behavior, real VoiceOver audio. List as skipped in the PR.
