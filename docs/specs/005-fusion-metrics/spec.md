# Scale + watch fusion metrics · feature 005 (V2)

Status: Approved (2026-12-26) · Issue [#205](https://github.com/NotFabianML/SomaFuse/issues/205) · Builds on [003 watch context](../003-watch-context/spec.md) · [V2 evaluation](../../ROADMAP.md#v2-evaluation-watch-companion-and-widgets-t022).

Apple Watch samples already sync to HealthKit on iPhone. This feature adds only metrics that need both the scale and watch data. A value that the Health app already shows by itself is not repeated here. Every output is an estimate for personal context. None is a diagnosis, a fitness grade or medical advice. The feature has no watch app and no new device capability. It reads from the same optional iPhone HealthKit connection as feature 003.

## User stories and independent acceptance tests

### US1 · VO2 max per kg of fat-free mass (P1)

FR01. For a weigh-in with a scale fat-free mass (FFM) estimate, Lab shows VO2 max per kg of FFM in mL/kg FFM/min, labelled as an estimate:

`VO2_FFM = VO2max_BW × weight_kg ÷ FFM_kg`

`VO2max_BW` is the HealthKit `vo2Max` sample in mL/(kg·min) of body weight. `weight_kg` is the weight of the same weigh-in. `FFM_kg` is the FFM that Lab already shows for that reading, from the model Lab labels as primary. Show the FFM model name and its existing evidence label next to the result. Choose the `vo2Max` sample whose start time is nearest the weigh-in time, within 14 days before or after. On a tie, choose the earlier sample. Show the sample date and its age in days. Round for display to one decimal. Keep the unrounded value. Version the calculation as `vo2max-per-ffm` v1.

Given a VO2 max of 40.0 mL/kg/min, a weight of 80.0 kg and an FFM of 64.0 kg, Lab shows 50.0 mL/kg FFM/min. Given samples 3 days before and 3 days after the weigh-in, Lab uses the earlier one. Given the only sample 15 days away, Lab hides the result and says why. Given no FFM estimate, no `vo2Max` sample, denied access, or FFM of zero or less, Lab hides the result and names the missing input. Verify that no HealthKit write occurs.

Limits. Apple's `vo2Max` is an estimate from walking, running or hiking workouts, not a laboratory test. The scale FFM is an unverified impedance estimate. Errors in both inputs multiply, so Lab shows the inputs next to the result and never shows a precision beyond one decimal. Normalizing to FFM is a research practice because fat mass adds weight but little oxygen uptake. The result is not a percentile, a fitness age or a rating, and Lab shows no reference ranges. Dividing VO2 max by FFM does not fully remove the effect of body size because the relationship has a nonzero intercept ([Toth et al. 1993](#evidence)), so the ratio is not compared across people. Lab uses it only to follow the same user over time: its trend separates a change in fitness from a change in body composition.

### US2 · Energy balance indicator (P2)

FR02. Lab shows a weight-trend-implied daily energy balance in kcal/day, labelled "energy balance indicator". Without intake data the app cannot derive total daily energy expenditure (TDEE) from weight alone, so this feature does not claim to. The indicator is the daily surplus or deficit that the weight trend implies. It is not an intake estimate and not a TDEE.

1. Take one daily trend value per local calendar day with the existing Trends `RollingMean` (`rolling-mean-7d`) over the confirmed weights in kg. Exclude weights that the user hid or deleted.
2. Fit a least-squares line through the daily trend values in the window. Its slope is `s` in kg/day.
3. `balance = s × 7700` kcal/day. Positive means a surplus. Negative means a deficit.

The window ends on the day of the latest weigh-in. Use 14 days. If the gate below fails at 14 days, extend by whole days up to 28 days and show the window used. Version the calculation as `energy-balance-weight-trend` v1.

Gate. Require at least 10 weigh-ins on at least 10 different local days, spanning at least 14 days inside the window. Otherwise hide the indicator and say how many more weigh-ins or days are needed.

Display. Show the indicator in the Lab energy section beside the existing BMR + mean active energy estimate from feature 003, with both labelled. The two figures are not combined, subtracted or merged. They answer different questions. The first is what the body weight trend implies. The second is a model-based expenditure estimate. A large gap between them signals unmeasured intake or estimate error, and the app does not interpret it. Show the window length, the number of weigh-ins and the slope in kg/week. Never show a recommended intake or target.

Given 14 daily trend values that fall by 0.05 kg/day, Lab shows −385 kcal/day. Given 9 weigh-ins over 20 days, Lab hides the indicator. Given 10 weigh-ins that all fall in 13 days, Lab extends the window up to 28 days and hides the indicator if the span is still under 14 days. Given no active-energy data, Lab still shows the indicator and hides only the adjacent estimate. Given a single outlier weigh-in, verify that the trend value moves by no more than the rolling mean allows.

Limits. The 7700 kcal/kg figure is the classic energy equivalent of one kg of body weight change from [Wishnofsky (1958)](#evidence). It assumes a fixed energy density for the tissue gained or lost and that the body does not adapt. [Hall (2008)](#evidence) shows that the energy per kg depends on the composition of the change and on time, so the rule overstates the deficit needed in the short term and understates adaptation over months. Scale weight also moves with water, glycogen, gut contents and sodium over days, which can dominate a 14-day window. The indicator does not use impedance output, so it does not depend on the unverified composition models.

### US3 · Weigh-in context (P2)

FR03. For each reading, the reading detail shows the following items when available. It shows no score, no readiness rating, no color grade and no advice.

| Item | HealthKit type | Rule |
|---|---|---|
| Sleep last night | `sleepAnalysis` | Total asleep time in hours and minutes. Reuse `HealthContext.sleep`: asleep samples that start in the night ending on the weigh-in's calendar day, clipped at the weigh-in, overlaps merged, own-app samples excluded. |
| Heart rate variability | `heartRateVariabilitySDNN` | The sample with the latest end time at or before the weigh-in, no more than 24 hours earlier. Show ms and the time. |
| Resting heart rate | `restingHeartRate` | The daily value of the weigh-in's local calendar day. Mean if there are several. Do not fall back to another day. Show bpm. |
| Wrist temperature deviation | `appleSleepingWristTemperature` | The night's sleeping wrist temperature minus the mean of the previous 14 nights with data. Require at least 5 prior nights. Show a signed difference in °C or °F by the app's temperature setting, never the absolute value. |

Each item is shown only if its data exists. A missing item is omitted, with no placeholder score. A screen with no items shows nothing. A short line explains the BIA caveat below once per reading detail when at least one item is shown.

Why context matters for BIA. Body water, recent food and drink, exercise and sleep timing change whole-body impedance, and impedance-based fat-free mass and body fat estimates then change with them, not only the tissue. The ESPEN guidelines list hydration status, recent meals, exercise and skin and body temperature among the conditions that affect results ([Kyle et al. 2004, part II](#evidence)). Lower glycogen binds less water, so a low-carbohydrate day or a long hard session shifts body water and scale weight. The scale cannot separate these effects. The context items let the user compare readings made under similar conditions. They do not correct readings, change equations or become inputs to any estimate. Readings are never modified.

Given a night of 7 h 20 min asleep, an HRV sample 3 h before the weigh-in, a resting heart rate for the day and 6 prior nights of temperature, verify all four items. Given an HRV sample 25 hours before the weigh-in, verify that the HRV item is omitted. Given only 4 prior nights, verify that the temperature item is omitted. Given a day with no resting heart rate but a value on the previous day, verify that the item is omitted. Change any context sample and verify that all equation outputs stay the same.

Limits. Apple Watch HRV is SDNN from short, irregular samples, so it is not comparable with RMSSD or with other devices ([Shaffer and Ginsberg 2017](#evidence)). Single values vary widely with posture, time of day and recent activity. Sleeping wrist temperature needs a supported watch (Series 8 or later, Ultra or later) and watchOS 9 or later. HealthKit stores the absolute value, so the app computes the deviation from its own baseline. This is not Apple's own deviation display and may differ from it. The app makes no claim about illness, fertility, recovery or readiness.

## HealthKit read types and permissions

| Type | Status | Used by |
|---|---|---|
| `vo2Max` | New | US1 |
| `heartRateVariabilitySDNN` | New | US3 |
| `appleSleepingWristTemperature` | New | US3 |
| `sleepAnalysis` | Existing | US3 |
| `restingHeartRate` | Existing (003) | US3 |
| `activeEnergyBurned` | Existing (003) | US2 adjacent estimate |
| `workoutType` | Existing | Not used by 005 |

- R01. Extend the one existing optional Connect Apple Health request in Profile with the three new read types. Explain the purpose before asking, in both languages. Use the existing iPhone HealthKit entitlement and request no write access for this feature. Lab and the reading detail never prompt for access. When new types are added, show the existing connect entry point again with the new purpose line. Do not re-prompt users who have not connected.
- R02. Update `NSHealthShareUsageDescription` in `Config/App.xcconfig` and `App/InfoPlist.xcstrings` to name the new types in both languages (see Strings).
- R03. HealthKit does not report whether read access was denied. A denied type returns no samples and is treated as unavailable. Partial grants leave each item using the data it can read. Denial, partial grants or unavailable HealthKit leave capture, history and existing estimates usable. Refresh on foreground so revoked access or deleted samples do not leave stale values.
- R04. Keep context samples and derived values in memory. Keep them out of exports, sync and the research dataset. Preserve source and time information during aggregation. Version each calculation. Add no network access.
- R05. Keep the calculations in Core and Science modules that have no SwiftUI, HealthKit or storage imports, and run them on synthetic fixtures. The HealthKit reader supplies plain values.
- R06. English and Spanish ship together. Support Dynamic Type, VoiceOver and reduced motion. VoiceOver reads each value, unit, date, source and the estimate label. Do not rely on color alone.

## Denial and missing-data behavior

| Situation | Behavior |
|---|---|
| HealthKit unavailable or access denied | All 005 items hidden. Capture, history and existing estimates work. No error alert. |
| Only some types readable | Each item uses the types it can read. Hidden items are not explained as "denied", since the app cannot know. |
| No FFM estimate for the reading | US1 hidden with "needs a fat-free mass estimate". |
| Weight missing or FFM ≤ 0 | US1 hidden. Never divide by zero. |
| `vo2Max` sample more than 14 days away | US1 hidden with the age of the nearest sample. |
| Fewer than 10 weigh-ins or span under 14 days | US2 hidden with the count still needed. |
| Cancelled read or view leaves | Late results are discarded. The view stays usable. |
| Future-dated or in-progress samples | Ignored. |

## Edge cases

- Use local calendar boundaries, including daylight saving changes.
- Own-app samples are excluded from sleep as in `HealthContext.sleep`. Apply the same source rule to every new type, so samples the app wrote are not read back.
- Sample units come from HealthKit. Convert explicitly: mL/(kg·min), ms, bpm, °C, kcal. Reject non-finite values.
- Weigh-ins edited or deleted after a calculation are re-evaluated on refresh.

## Success criteria

- SC01. Synthetic fixtures verify the US1 arithmetic, nearest-sample selection, tie rule, the 14-day limit and all hidden states.
- SC02. Synthetic fixtures verify the US2 slope, the 7700 conversion, window extension, the weigh-in gate and independence from impedance outputs.
- SC03. Synthetic fixtures verify each US3 item rule, omission of missing items, and that no equation output changes when context samples change.
- SC04. Denial, partial access, cancellation and zero HealthKit writes leave core flows usable. Device verification covers the read request with new types and Watch-sourced samples on a physical iPhone. Physical gates stay open until run.
- SC05. Both locales and appearances pass checks for Dynamic Type, VoiceOver and reduced motion.

## Strings

| Key | English | Español |
|---|---|---|
| `fusion.vo2ffm.title` | VO2 max per kg of fat-free mass (estimate) | VO2 máx. por kg de masa libre de grasa (estimación) |
| `fusion.vo2ffm.unit` | mL/kg FFM/min | mL/kg MLG/min |
| `fusion.vo2ffm.source` | VO2 max from %@ · fat-free mass from %@ | VO2 máx. del %@ · masa libre de grasa de %@ |
| `fusion.vo2ffm.needsFFM` | Needs a fat-free mass estimate. | Requiere una estimación de masa libre de grasa. |
| `fusion.vo2ffm.needsVO2` | No VO2 max within 14 days. Nearest: %d days away. | Sin VO2 máx. en 14 días. La más cercana: a %d días. |
| `fusion.energy.title` | Energy balance indicator | Indicador de balance energético |
| `fusion.energy.explain` | Implied by your weight trend. Not your intake or your total daily energy. | Implícito en tu tendencia de peso. No es tu ingesta ni tu gasto energético diario total. |
| `fusion.energy.window` | %d weigh-ins over %d days | %d pesajes en %d días |
| `fusion.energy.slope` | Trend %@ kg/week | Tendencia %@ kg/semana |
| `fusion.energy.surplus` | Surplus | Superávit |
| `fusion.energy.deficit` | Deficit | Déficit |
| `fusion.energy.needMore` | Needs at least 10 weigh-ins over 14 days. | Requiere al menos 10 pesajes en 14 días. |
| `fusion.context.title` | Context for this weigh-in | Contexto de este pesaje |
| `fusion.context.sleep` | Sleep last night | Sueño de anoche |
| `fusion.context.hrv` | Heart rate variability (SDNN) | Variabilidad de la frecuencia cardíaca (SDNN) |
| `fusion.context.restingHR` | Resting heart rate | Frecuencia cardíaca en reposo |
| `fusion.context.wristTemp` | Wrist temperature vs. your usual | Temperatura de la muñeca vs. tu habitual |
| `fusion.context.caveat` | Hydration, food, exercise and sleep change body impedance. Compare readings made under similar conditions. | La hidratación, la comida, el ejercicio y el sueño cambian la impedancia corporal. Compara pesajes hechos en condiciones similares. |
| `fusion.estimateNote` | Estimate for context only. Not a diagnosis. | Estimación solo como contexto. No es un diagnóstico. |
| `fusion.purpose` | Read VO2 max, heart rate variability and sleeping wrist temperature to show context with your readings. | Leer el VO2 máx., la variabilidad de la frecuencia cardíaca y la temperatura de la muñeca al dormir para mostrar contexto con tus pesajes. |
| `NSHealthShareUsageDescription` | SomaFuse reads workouts, sleep, activity, heart and VO2 max data you choose so it can show context next to your readings. | SomaFuse lee los entrenamientos, el sueño, la actividad y los datos del corazón y del VO2 máx. que elijas para mostrar contexto junto a tus pesajes. |

## Evidence

Each entry was checked against PubMed, the publisher or Apple on 2026-12-26.

- **FFM normalization of VO2 max.** Goran M, Fields DA, Hunter GR, Herd SL, Weinsier RL. Total body fat does not influence maximal aerobic capacity. Int J Obes 2000;24(7):841–848. [doi:10.1038/sj.ijo.0801241](https://doi.org/10.1038/sj.ijo.0801241). After adjusting for FFM, fat mass had no significant effect on VO2 max. Toth MJ, Goran MI, Ades PA, Howard DB, Poehlman ET. Examination of data normalization procedures for expressing peak VO2 data. J Appl Physiol 1993;75(5):2288–2292. The ratio method can give spurious between-group results, which is why FR01 is used within a person only. Neither study validates a threshold for this app, and the result has no reference range.
- **Apple VO2 max.** Apple. [Using Apple Watch and iPhone to estimate Cardio Fitness with VO2 max](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf) (white paper, updated December 2026). The estimates are submaximal predictions from heart rate during activity. HealthKit units are mL/(kg·min).
- **7700 kcal/kg.** Wishnofsky M. Caloric equivalents of gained or lost weight. Am J Clin Nutr 1958;6(5):542–546. PMID [13594881](https://pubmed.ncbi.nlm.nih.gov/13594881/). Hall KD. What is the required energy deficit per unit weight loss? Int J Obes 2008;32(3):573–576. PMID [17848938](https://pubmed.ncbi.nlm.nih.gov/17848938/). Hall shows the energy density of weight change depends on initial body fat and is not constant, which is why the output is an indicator and not a TDEE.
- **BIA conditions and the foot-to-foot limit.** Kyle UG, Bosaeus I, De Lorenzo AD, et al. Bioelectrical impedance analysis—part II: utilization in clinical practice. Clin Nutr 2004;23(6):1430–1453. PMID [15556267](https://pubmed.ncbi.nlm.nih.gov/15556267/). BIA works in subjects with stable water and electrolyte balance, and segmental BIA needs further validation. A four-electrode foot-to-foot scale has no segmental electrode placement. The related Kyle et al. 2001 entry in [the research guide](../../RESEARCH.md) (PMID [11312069](https://pubmed.ncbi.nlm.nih.gov/11312069/)) is already registered.
- **Glycogen and body water.** Fernández-Elías VE, Ortega JF, Nelson RK, Mora-Rodriguez R. Relationship between muscle water and glycogen recovery after prolonged exercise in the heat in humans. Eur J Appl Physiol 2015;115(9):1919–1926. PMID [25911631](https://pubmed.ncbi.nlm.nih.gov/25911631/). Each gram of muscle glycogen is stored with at least about 3 g of water. The spec uses this only for the context caveat.
- **HRV.** Shaffer F, Ginsberg JP. An overview of heart rate variability metrics and norms. Front Public Health 2017;5:258. PMID [29034226](https://pubmed.ncbi.nlm.nih.gov/29034226/). SDNN depends on the recording window, and short-term norms are not interchangeable.
- **Sleep.** The existing sleep rules and threshold evidence are in [the research guide](../../RESEARCH.md#short-sleep-context-trends). Watson et al. 2015, Sleep 38(6):843–844 ([DOI](https://doi.org/10.5665/sleep.4716)).
- **Wrist estimates of energy.** Wrist-worn device energy estimates have known error ([Shcherbina et al. 2017](https://pubmed.ncbi.nlm.nih.gov/28538708/)). The indicator does not use watch energy. The adjacent 003 estimate does.

## Not in scope

- **Segmental arm or leg mass.** A four-electrode foot-to-foot single-frequency scale measures one whole-body path and cannot resolve limbs ([Kyle et al. 2004](#evidence)).
- **The watch as an electrode.** Apple Watch exposes no bioimpedance sensor to third-party apps.
- A watchOS app, widgets, a readiness or recovery score, an intake or TDEE claim, intake logging, targets or coaching, machine learning, and copying Health values that the Health app already shows alone.
