# Roadmap

[24 delivery issues](https://github.com/NotFabianML/SomaFuse/issues) · [SomaFuse Roadmap board](https://github.com/users/NotFabianML/projects/1) (access restricted) · [Dependency checklist](specs/001-personal-alpha/tasks.md)

| Phase | Tasks | Exit |
|---|---|---|
| V1 foundation | T001–004 | Personal signing, CI, adapter contract and protected history |
| V1 capture | T005–008 | Confirmed bilingual offline scale or manual reading |
| V1 estimates | T009–012 | Complete metric coverage review and transparent Lab |
| V1 context | T013–015 | Permission-aware Watch context, optional measured weight export and trends |
| V1 research | T016–019 | Paired validation, calibration, spectroscopy fixtures and a voluntary study protocol |
| V1 readiness | T020–021 | Portability, deletion, accessibility and privacy review |
| V2 | T022–024 | Evaluate watchOS, glanceable features, non-health preferences and advanced trends |

All research is part of V1. An inconclusive result is acceptable when reproducible and disclosed. Unsupported outputs stay unavailable. No additional vendor integration is scheduled. Community extensions follow the adapter contract.

## V2 evaluation: watch companion and widgets (T022)

Status: evaluation only. No feature is approved for build. Each approved feature needs its own spec under `docs/specs/`.

Default stance: no health values on the Lock Screen or in notifications without explicit opt-in. Values stay inside the app unless the user turns on a specific surface.

Context: HealthKit on iPhone already receives Watch-sourced samples (T013). A watch app would add a second target and a second HealthKit surface for little new data.

| Feature | Benefit | Privacy risk | Signing and entitlements | Recommendation |
|---|---|---|---|---|
| Home Screen widget ([WidgetKit](https://developer.apple.com/documentation/widgetkit)) | Latest weight at a glance | Value visible to anyone who sees the Home Screen | Widget extension target; App Group to share data. Personal Team: verify App Group | Defer. Needs an extension and shared store for small gain over Today. |
| Lock Screen widget ([WidgetKit](https://developer.apple.com/documentation/widgetkit)) | Quick check without unlocking | Shows health values on a locked device | Same as Home Screen widget | Reject for values. Revisit only a value-free "open SomaFuse" shortcut. |
| Live Activity ([ActivityKit](https://developer.apple.com/documentation/activitykit)) | Shows a measurement session in progress | Session state and values appear on Lock Screen and Dynamic Island | Widget extension, activity support key in Info.plist. Personal Team: verify | Reject. Weigh-ins last seconds, so the surface adds little and exposes values. |
| Reminders (local notifications) | Weekly weigh-in nudge | Lock Screen text. Risk is low if text has no values | Notification permission only. No entitlement. Works on Personal Team | Approve for spec. Opt-in, off by default, generic text only (for example "Time to weigh in"). |
| [Watch context (spec 003)](specs/003-watch-context/spec.md) | Daily energy in Lab and resting heart rate in Trends | Health values stay in the app | Optional reads through existing iPhone HealthKit capability | Draft spec. Reuse samples already synced to iPhone. |
| [watchOS companion (spec 004), superseded by #204](specs/004-watch-app/spec.md) | Latest weigh-in in the app. Days since weigh-in on the watch face. | Sharing defaults off. Face weight requires a separate opt-in. | Embedded watchOS target and device pairing. No Watch HealthKit. Verify Personal Team signing. | Draft spec. Verify signing and pairing before build approval. |

## V2 status (0.5.0, 2026-12-26)

- Shipped [scale + watch fusion metrics (spec 005)](specs/005-fusion-metrics/spec.md) ([#205](https://github.com/NotFabianML/SomaFuse/issues/205), [PR #212](https://github.com/NotFabianML/SomaFuse/pull/212), [PR #213](https://github.com/NotFabianML/SomaFuse/pull/213), [PR #214](https://github.com/NotFabianML/SomaFuse/pull/214)): VO2 max per kg of fat-free mass, an energy balance indicator from the weight trend, and weigh-in context from sleep, HRV, resting heart rate and wrist temperature.
- Shipped reading detail, favorability-colored change lines on Lab cards, and Delete all on All readings ([PR #215](https://github.com/NotFabianML/SomaFuse/pull/215)).
- Fixed the swipe crash on Today.
- Physical checks are pending: the new Health read prompt (VO2 max, HRV, wrist temperature, sleep) and reminder delivery.

## V2 status (0.4.0, 2026-12-26)

- Shipped [Reminders (spec 002)](specs/002-reminders/spec.md) ([#150](https://github.com/NotFabianML/SomaFuse/issues/150), [PR #159](https://github.com/NotFabianML/SomaFuse/pull/159)).
- Shipped [Watch context (spec 003)](specs/003-watch-context/spec.md) ([#156](https://github.com/NotFabianML/SomaFuse/issues/156), [PR #158](https://github.com/NotFabianML/SomaFuse/pull/158), [PR #160](https://github.com/NotFabianML/SomaFuse/pull/160)).
- Shipped [watchOS glance, days-since complication and face-weight opt-in (spec 004)](specs/004-watch-app/spec.md) ([#165](https://github.com/NotFabianML/SomaFuse/issues/165), [PR #166](https://github.com/NotFabianML/SomaFuse/pull/166), [PR #173](https://github.com/NotFabianML/SomaFuse/pull/173), [PR #176](https://github.com/NotFabianML/SomaFuse/pull/176)).
- Shipped section accents, live weigh-in feedback and weigh-in transitions ([#151](https://github.com/NotFabianML/SomaFuse/issues/151), [PR #161](https://github.com/NotFabianML/SomaFuse/pull/161), [PR #163](https://github.com/NotFabianML/SomaFuse/pull/163), [PR #167](https://github.com/NotFabianML/SomaFuse/pull/167), [PR #190](https://github.com/NotFabianML/SomaFuse/pull/190)).
- Shipped guided profile setup on Today ([#185](https://github.com/NotFabianML/SomaFuse/issues/185), [PR #186](https://github.com/NotFabianML/SomaFuse/pull/186)).
- Shipped UX audit fixes for Today, weigh-in, Lab, Trends and Profile ([#192](https://github.com/NotFabianML/SomaFuse/issues/192), [PR #193](https://github.com/NotFabianML/SomaFuse/pull/193), [PR #194](https://github.com/NotFabianML/SomaFuse/pull/194)).
- Shipped Trends performance ([#152](https://github.com/NotFabianML/SomaFuse/issues/152), [PR #157](https://github.com/NotFabianML/SomaFuse/pull/157)) and motion polish ([PR #174](https://github.com/NotFabianML/SomaFuse/pull/174)).
- Shipped CI smoke tier, split UI tests and affected-package selection ([#153](https://github.com/NotFabianML/SomaFuse/issues/153), [PR #154](https://github.com/NotFabianML/SomaFuse/pull/154), [PR #164](https://github.com/NotFabianML/SomaFuse/pull/164), [PR #171](https://github.com/NotFabianML/SomaFuse/pull/171)).
- Fixed V2 review findings ([PR #180](https://github.com/NotFabianML/SomaFuse/pull/180), [PR #181](https://github.com/NotFabianML/SomaFuse/pull/181)). 0.3.1 does not build; 0.3.2 restores the project settings ([PR #187](https://github.com/NotFabianML/SomaFuse/pull/187)).
- Removed the watch glance app, complication and face weight ([#204](https://github.com/NotFabianML/SomaFuse/issues/204)). Watch-recorded energy and resting heart rate still arrive through Apple Health.
- Physical checks are pending: reminder delivery and the Health read prompt.

Next steps:

- Run the pending physical checks above on the iPhone.
- Re-check [Apple review rule 5.1.3](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research) before any new surface shows health values outside the app.
- #136 (comparison with Zepp) and #23 (paid team for iCloud preferences) stay open.
