# Watch context · feature 003 (V2)

Approved for build on 2026-12-26 under the owner's V2 green light · Part of [#22](https://github.com/NotFabianML/SomaFuse/issues/22) · [V2 evaluation](../../ROADMAP.md#v2-evaluation-watch-companion-and-widgets-t022).

Apple Watch samples already sync to HealthKit on iPhone. The current reader offers optional, read-only access to workouts and sleep. This feature uses the same iPhone HealthKit connection.

## User stories and independent acceptance tests

### US1 · See estimated total daily energy in Lab (P1)

FR01. Lab shows estimated total daily energy in kcal/day. Add the existing Cunningham BMR estimate to the mean of daily HealthKit `activeEnergyBurned` totals over the last seven completed local calendar days. Average days with data and show coverage as days with data out of seven. Show the BMR model, its estimate label, and the active-energy contribution. Hide the total if either input is unavailable. Never write the estimate to Apple Health.

Given a BMR of 1,500 kcal/day and seven completed daily totals from 100 to 700 kcal in 100 kcal steps, Lab shows an estimate of 1,900 kcal/day. Given no active-energy data, denied access, or a missing BMR input, Lab hides the total. Verify that no HealthKit write occurs.

### US2 · Overlay resting heart rate in Trends (P2)

FR02. Trends offers an optional resting heart rate line, off by default. Show one value per local calendar day from HealthKit `restingHeartRate`. Use the mean if a day has multiple values. Label the line and its own axis in beats per minute (bpm). Leave gaps for missing days. Resting heart rate is context only and never feeds equations.

Given resting heart rate samples on two days with a missing day between them, turn on the overlay and verify both values, the gap and the separate axis. Turn it off and verify that the line and axis disappear. Change the heart rate samples and verify that equation outputs stay the same.

### US3 · Keep the post-workout flag on a weigh-in (P2)

FR03. When the most recent workout ended less than two hours before a weigh-in, use the existing post-workout flag once. Keep the existing flag rules for other readings.

Given a workout that ended 90 minutes before a weigh-in, verify that the reading shows one existing post-workout flag. Repeat with the workout ending exactly two hours before the weigh-in and verify that feature 003 adds no flag and leaves the existing rule in effect.

## Requirements

- R01. Extend the existing optional Connect Apple Health request in Profile to include `activeEnergyBurned` and `restingHeartRate` in one read request. Explain the purpose before asking. Use the existing iPhone HealthKit entitlement and request no write access for this feature.
- R02. Denial, partial grants or unavailable HealthKit leave capture, history and existing estimates usable. Each context display uses the data it can read. Lab and Trends never prompt for access.
- R03. Follow the existing HealthKit privacy rules. Keep context samples and derived values in memory. Keep them out of exports and sync. Preserve source and time information during aggregation. Version the daily energy calculation.
- R04. English and Spanish ship together. Support Dynamic Type, VoiceOver and reduced motion. Make chart dates, values, gaps and units available to VoiceOver. Distinguish the overlay without relying on color alone.

## Edge cases

- Missing energy days are excluded from the mean. A reported zero counts as a day with data. Today is excluded. Use local calendar boundaries across daylight saving changes.
- A read can return no samples after denial. Treat an empty result as unavailable. Refresh on foreground so revoked access or deleted samples do not leave stale values.
- Cancellation leaves the view usable and discards late results. An in-progress workout or a workout ending after the weigh-in does not qualify as a prior workout.

## Success criteria

- SC01. Synthetic fixtures verify the energy sum, coverage, missing inputs and zero HealthKit writes.
- SC02. Synthetic fixtures verify gaps in the heart rate overlay, equation independence and a single existing post-workout flag.
- SC03. Denial, partial access and cancellation leave core flows usable. Device verification covers the read request and Watch-sourced samples synced to iPhone.
- SC04. Both locales and appearances pass checks for Dynamic Type, VoiceOver and reduced motion.

## Strings

| Key | English | Español |
|---|---|---|
| `watchContext.energy.title` | Estimated total daily energy | Gasto energético diario total estimado |
| `watchContext.energy.bmr` | Estimated basal metabolic rate | Tasa metabólica basal estimada |
| `watchContext.energy.active` | Mean daily active energy | Promedio diario de energía activa |
| `watchContext.energy.coverage` | %d of 7 days with data | %d de 7 días con datos |
| `watchContext.restingHeartRate` | Resting heart rate | Frecuencia cardíaca en reposo |
| `watchContext.restingHeartRate.axis` | Resting heart rate (bpm) | Frecuencia cardíaca en reposo (lpm) |
| `watchContext.purpose` | Read active energy for Lab and resting heart rate for Trends. | Leer la energía activa para el laboratorio y la frecuencia cardíaca en reposo para las tendencias. |

## Evidence

Basal metabolism and activity energy are standard components of total daily energy expenditure. The full decomposition also includes the thermic effect of food. This simplified estimate has no separate term for it. [FAO/WHO/UNU, Human energy requirements (2004), sections 2.3–2.4](https://www.fao.org/4/y5686e/y5686e04.htm).

The BMR input uses the existing unverified Cunningham model in Lab. Wrist estimates of energy expenditure have known error. Validation work that included Apple Watch found substantial energy expenditure errors across devices. [SomaFuse research guide](../../RESEARCH.md) · [Shcherbina et al. (2017)](https://pubmed.ncbi.nlm.nih.gov/28538708/).

## Not in scope

High step day flags, step-count access, a watchOS app, widgets and Live Activities. A high step day flag would need evidence for a threshold relevant to weigh-ins.
