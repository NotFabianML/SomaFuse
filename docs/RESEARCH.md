# Measurement and research scope

## What the scale can support

Treat the Xiaomi as foot-to-foot with a single magnitude signal, pending [device verification](DEVICES.md). The working frequency assumption is 50 kHz [based on community investigation](https://github.com/oliexdev/openScale/issues/1589). Magnitude alone cannot uniquely determine resistance and reactance. Record the signal type explicitly.

[Xiaomi lists 13 outputs](https://www.mi.com/ar/product/mi-body-composition-scale-2/). The specific Zepp version, region and units must be compared locally. The table defines V1 coverage and research work. No proprietary formula parity is assumed.

| Output | Planned treatment |
|---|---|
| Weight | Direct stabilized kg with display conversion |
| BMI | kg divided by squared height in metres, if valid. BMI v1 uses a positive scalar weight in kg and height in metres from validated cm, per the [CDC definition](https://www.cdc.gov/bmi/about/index.html). Unit kg/m². No category, diagnosis, threshold or accuracy claim. Conflicting weight samples, a missing profile or height and non-finite results stay unavailable with reasons. |
| Body fat % | Compatible versioned estimate. Derive fat kg from total kg times percent divided by 100. |
| Muscle mass | Priority comparison. Retain the vendor definition and unit. Verify a compatible equation or display an explicitly user-entered vendor reference. Never equate it with skeletal muscle or fat-free mass. |
| Body water | Model estimate with explicit units. Avoid hydration diagnoses. |
| Protein % | Vendor reference pending compatible evidence. No dietary advice. |
| Visceral fat | Vendor index with scale definition, never infer anatomical volume |
| Basal metabolism | Document equation, population and units if eligible. No intake recommendations. |
| Bone mass | Vendor estimate only. Distinguish from bone density. |
| Body age, ideal weight, body type, health score | Four vendor comparisons in Lab with definitions if available. No targets or invented scores. |

Keep impedance in ohms. Derive fat-free kg only from compatible total and fat kg from one session. Preserve vendor references separately from calculations. For every missing result explain which input, rights or evidence are missing. No scraping or Zepp account connection.

## Model compatibility

Inspect [MyOhm's Swift implementation](https://github.com/santifs/myohm/blob/3b63b10ee101af606581d6a68b335cab8400de70/mobile/ios/BioMessAppPackage/Sources/BioMessAppFeature/Myohm/Domain/BodyComposition.swift) and [Scagliusi's research](https://santiagofs.com/research). Use its model selection and quality-control ideas with independently reviewed thresholds.

- [Kyle](https://pubmed.ncbi.nlm.nih.gov/11312069/) requires compatible whole-body resistance and reactance. Block on Xiaomi.
- [Matias](https://pubmed.ncbi.nlm.nih.gov/32770535/) uses athlete-specific data and a different pathway. [Houtkooper](https://doi.org/10.1152/jappl.1992.72.1.366) concerns youth. Neither is a default for an adult foot-to-foot scale.
- [Moissl](https://doi.org/10.1088/0967-3334/27/9/012) and [Chamney](https://doi.org/10.1093/ajcn/85.1.80) are candidates for a separate spectroscopy test harness. Require suitable spectra and verify fit residuals before inference.
- Review [foot-to-foot research](https://pubmed.ncbi.nlm.nih.gov/9107636/), the [equation review](https://pubmed.ncbi.nlm.nih.gov/38812005/) and [consumer device validation](https://pubmed.ncbi.nlm.nih.gov/36404739/) before enabling any model. Record population, units, protocol, reference method, error and licensing in its registry entry.

The local `Packages/Science` Registry (T010) holds one verified entry, BMI v1. Kyle, Matias, Moissl and Chamney are registered as unverified with the citations above, so they always return `unsupportedModel` plus any topology, frequency or measurement restriction. Their entries record necessary signals only (Kyle: hand-to-foot path, 50 kHz, resistance and reactance; Moissl and Chamney: hand-to-foot path, more than one frequency, resistance and reactance). Meeting them does not enable a model. Impedance magnitude never satisfies resistance or reactance. Models from MyOhm or any unregistered identifier are refused with `unsupportedModel`. The unverified entries use fat-free mass as a reserved target for T011 and produce no output. No equation code is reproduced.

Conflicting weights (BMI v1) are detected on canonical kilograms with an absolute tolerance of 1e-6 kg (`EquationRegistry.weightConflictToleranceKilograms`). Rationale: the same weight entered in pounds and as its kilogram conversion differs by about 1e-14 kg of floating-point error, while the smallest real scale resolution is about 0.01 kg, so 1e-6 kg is far above rounding noise and far below any real reading difference. Exact Double equality is not used. `Estimate` accepts an available outcome only in the canonical unit of its metric (kilogram, ohm, degree, percent or kg/m²), so a non-canonical quantity such as 70 lb can never be read later as kilograms. A verified entry whose signal requirements are met but whose calculation is `notImplemented` returns `unsupportedModel`.

### Output catalog (T011)

`OutputCatalog.v1` (`Packages/Science/Registry/Sources/OutputCatalog.swift`, version `1`) records the status of all 13 advertised outputs: weight is `measured`, BMI is `estimated` by the verified BMI v1 model, and every other output is `unavailable` with typed `CatalogReason` values. Muscle mass keeps its own `muscleMass` metric and is never linked to `fatFreeMass`. Body age, ideal weight, body type and health score are vendor comparisons only (`notACompositionMeasure`). No new equation is added; compatible composition equations wait for #9.

### Trend units (T015)

`rolling-mean-7d` v1 (`Packages/Science/Trends`) averages kilograms only. Every reading enters it as the canonical kilogram value of a Core `Observation`, which converts from the recorded unit with exact factors: 1 lb = 0.45359237 kg (international avoirdupois pound, 1959 definition) and 1 jin = 0.5 kg (market jin). The raw input and its unit stay on the observation and are never rewritten. A unit switch inside a window therefore changes no result beyond floating-point rounding. Display converts the mean to the latest reading's unit afterwards. The window is trailing calendar time (`date > t - 7 days` and `date <= t`), not a sample count. Missing days are never filled, and a point needs at least 3 readings in its window. Output semantics are unchanged, so the model stays at v1. Model-break markers wait for persisted estimates.

### Spectroscopy harness (T018)

`Packages/Science/Spectra` (target `SomaFuseSpectra`) fits a single-dispersion Cole model, Z(f) = R∞ + (R0 − R∞) / (1 + (j2πfτ)^α) ([Cole 1940](https://doi.org/10.1101/SQB.1940.008.01.013); model choice follows the Moissl and Chamney spectroscopy context above), to a spectrum of points (frequency in Hz, resistance and reactance in ohm; reactance is the imaginary part of Z, negative when capacitive). Fitting is deterministic Levenberg–Marquardt on resistance and reactance residuals with a data-derived start and at most 500 iterations. Output is R0, R∞, τ (with characteristic frequency 1/(2πτ)), α, residual RMS in ohm and relative residual (RMS over mean |Z|), tagged `cole-single-dispersion` version 1. Thresholds: at least 5 distinct frequencies, relative residual at most 0.02, R0 > R∞ > 0, 0 < α ≤ 1. Rejections are typed: `singleFrequency`, `insufficientFrequencies`, `missingPhase` (a point without reactance, so magnitude alone never qualifies), `nonFinite`, `nonConvergence`, `nonPhysical`, `poorFit`. Limits: synthetic fixtures only, thresholds are unreviewed starting values, and no Moissl or Chamney equation is implemented, so no body composition is produced. Hardware integration is out of scope.

## Fusion

Start with context flags and matched comparisons. Keep the scale baseline visible. Use the [validation protocol](VALIDATION.md) to evaluate calibration and any deterministic context rule. No learning algorithms. A closer match to Zepp establishes agreement only.
