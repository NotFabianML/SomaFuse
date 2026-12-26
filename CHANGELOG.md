# Changelog

## 0.5.0

### Added

- Scale + watch metrics (spec 005), read from Apple Health with no watch app:
  - VO2 max per kg of fat-free mass, for following your own changes over time.
  - An energy balance indicator from your weight trend. It needs 10 weigh-ins over 14 days.
  - Weigh-in context: the previous night's sleep, HRV, resting heart rate and wrist temperature change.
- Reading detail: tap a reading on Today or All readings to see its context.
- Lab cards show the change since the previous reading. The color follows whether the change is favorable for that metric (green or orange), and weight and BMI stay neutral.
- Delete all on the All readings screen, with a confirmation.

### Changed

- Removed the watch glance app, the days-since complication and the face weight. Apple Watch data still comes in through Apple Health.
- Delete confirmations point at the reading you swiped, and Delete all opens from its button, on Today and on All readings.
- Apple Health asks for VO2 max, HRV, wrist temperature and sleep.

### Fixed

- Swiping a reading on Today no longer crashes the app.

## 0.4.0

### Added

- Guided profile setup on Today. A card asks for height, birth date and sex in one sheet, so Lab can show estimates.
- The weigh-in sheet cross-fades between searching, review, failure and saved. With Reduce Motion it only fades.

### Changed

- Manual entry explains why Save is disabled, and shows validation as you type.
- At large text sizes, the weigh-in confirm buttons stay on screen, and the weigh action stays visible next to the setup card.
- The live weight looks provisional until the scale settles.
- The scale name no longer ends in part of the Bluetooth ID.
- The Today disclaimer is no longer hidden behind the floating weigh button.
- Lab cards no longer show internal model IDs. Unavailable cards say what is missing. "Studied in" appears only for real study populations.
- "Stock app" wording is now "From your scale's app".
- Trends says "since your first reading" for a short history, and picks a range that fits your data.
- The Height and Birth date rows in Profile look tappable, like Sex.

## 0.3.2

### Fixed

- Restore the project build settings that the 0.3.1 release commit emptied by mistake. 0.3.1 does not build; use 0.3.2.

## 0.3.1

### Fixed

- The success haptic and the VoiceOver "Reading saved" announcement now play after a scale weigh-in. With VoiceOver on, the sheet stays open longer.
- If you connected Apple Health before 0.2.0, Profile now offers to allow energy and heart rate.
- Reminder changes can no longer leave a reminder scheduled while the toggle shows off.
- Reading times follow time zone and language changes without a relaunch.
- The daily energy card hides when your latest reading is more than 14 days old.
- Resting heart rate days are correct on daylight-saving days.
- The watch complication refreshes after a unit change. A replayed clear no longer resets the watch-face opt-in. A newer phone payload no longer wipes watch data.

## 0.3.0

### Added

- Add a watch complication that shows days since your last weigh-in.
- Optionally show your latest weight on the rectangular complication. This is off by default and set on the watch.

### Changed

- Values on Today and Trends roll smoothly to new numbers, new readings slide into History, and Trends charts animate when you switch the measure or date range. Reduce Motion turns all of these off.

### Developer

- `.claude/scripts/affected.sh` runs only the tests your changes touch, and shares package selection with CI.

### Known limits

- iPhone-to-watch delivery is unverified on the simulator.
- On a free Personal Team, App Group provisioning for the watch needs a device check. RELEASE.md step 5 describes the fallback.

## 0.2.0

### Added

- Set an optional weekly weigh-in reminder.
- See estimated total daily energy in Lab.
- Overlay resting heart rate in Trends with Apple Health data.
- Share your latest confirmed weigh-in and weight change with the Apple Watch app from Profile.

### Changed

- Find your way with distinct section colors and see live feedback during scale weigh-ins.
- Open all readings from one link on Today, and see next steps when Lab or Trends is empty.
- See the rolling average window directly in Trends.
- Load and switch date ranges faster in Trends.

### Fixed

- Trends VoiceOver reads values in your chosen display unit.
- Trends labels standard deviation and removes duplicate formula comparisons.

### Developer

- Pull requests run a smoke tier. The full UI suite runs weekly.
- UI tests are split into focused test classes.

### Known limits

- iPhone-to-watch delivery is unverified on the simulator.
- The watch complication is deferred.
- Physical device checks are pending for reminders, the Health read prompt and the watch.

## 0.1.0 personal alpha (2026-12-26)

### Added

- Confirm a scale weigh-in and save weight and impedance, or enter weight manually.
- Explore Lab estimates in Summary and Technical views. Open saved readings to see the inputs and assumptions behind their estimates.
- Track changes in Trends with a rolling average, an uncertainty band, and workout and short-sleep markers.
- Compare body fat, muscle, body water and basal metabolism over time in Trends, one line per formula, with formula-update breaks and a summary of how far formulas differ.
- Connect Apple Health to use workout and sleep context. Opt in separately to export confirmed scale weights.
- Use SomaFuse in English or Spanish.

### Changed

- Manage optional personal details, display units, Apple Health, and saved data in Profile.
- Choose a Trends date range and scrub the chart to inspect individual readings.
- Use a compact weigh-in button at large text sizes. Today and Trends support VoiceOver.

### Fixed

- Scale sessions wait for impedance after weight settles and keep readings tied to one scale.
- Apple Health export surfaces write failures and handles retries without duplicating weights.
- Lab values and headers wrap at accessibility text sizes. Buttons are easier to read in dark mode.

### Security & privacy

- Readings stay on your device. No account is required.
- Delete individual readings, erase local data from Profile, or share a JSON or CSV export.
- Apple Health weight export is off by default. SomaFuse checks consent before each write.

### Science

- Lab shows Mi Fit and Zepp-compatible estimates alongside published research estimates when inputs allow. Stock-app ranges appear where available.
- Stock-app formulas match the community reference exactly on 40 fixture cases and 20,000 random inputs.
- Lab labels the evidence behind each estimate and shows validation populations and reported error where available.

### Known limits

- Composition accuracy needs independent validation against DXA.
- The Kushner and Sun total body water equations are pending verification.
- The Personal Team signing profile expires on 2027-01-01.
- iCloud requires a paid Apple Developer team.
