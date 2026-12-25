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

Wu 2015 is registered as `wu-2015-ffm` (unverified): foot-to-foot, 50 kHz, |Z|, fat-free mass, with population (n = 554, 16–75 y, BMI 15.8–43.1) enforced as restrictions. `OutputCatalog.v1` (`Packages/Science/Registry/Sources/OutputCatalog.swift`, version `1`) records the status of all 13 advertised outputs: weight is `measured`, BMI is `estimated` by the verified BMI v1 model, and every other output is `unavailable` with typed `CatalogReason` values. Muscle mass keeps its own `muscleMass` metric and is never linked to `fatFreeMass`. Body age, ideal weight, body type and health score are vendor comparisons only (`notACompositionMeasure`). No new equation is added; compatible composition equations wait for #9.

### Trend units (T015)

`rolling-mean-7d` v1 (`Packages/Science/Trends`) averages kilograms only. Every reading enters it as the canonical kilogram value of a Core `Observation`, which converts from the recorded unit with exact factors: 1 lb = 0.45359237 kg (international avoirdupois pound, 1959 definition) and 1 jin = 0.5 kg (market jin). The raw input and its unit stay on the observation and are never rewritten. A unit switch inside a window therefore changes no result beyond floating-point rounding. Display converts the mean to the latest reading's unit afterwards. The window is trailing calendar time (`date > t - 7 days` and `date <= t`), not a sample count. Missing days are never filled, and a point needs at least 3 readings in its window. Output semantics are unchanged, so the model stays at v1. Model-break markers wait for persisted estimates.

Longer windows (14, 30, 90 days) use ids `rolling-mean-14d`, `-30d`, `-90d` at v1 with the same rules as 7 days. Each window reports n, mean and standard error SE = s/√n with s the sample SD (n−1); SE is unavailable below the minimum samples. Descriptive statistics only. Estimates are segmented at every model id or version change and windows never span a break.

### Spectroscopy harness (T018)

`Packages/Science/Spectra` (target `SomaFuseSpectra`) fits a single-dispersion Cole model, Z(f) = R∞ + (R0 − R∞) / (1 + (j2πfτ)^α) ([Cole 1940](https://doi.org/10.1101/SQB.1940.008.01.013); model choice follows the Moissl and Chamney spectroscopy context above), to a spectrum of points (frequency in Hz, resistance and reactance in ohm; reactance is the imaginary part of Z, negative when capacitive). Fitting is deterministic Levenberg–Marquardt on resistance and reactance residuals with a data-derived start and at most 500 iterations. Output is R0, R∞, τ (with characteristic frequency 1/(2πτ)), α, residual RMS in ohm and relative residual (RMS over mean |Z|), tagged `cole-single-dispersion` version 1. Thresholds: at least 5 distinct frequencies, relative residual at most 0.02, R0 > R∞ > 0, 0 < α ≤ 1. Rejections are typed: `singleFrequency`, `insufficientFrequencies`, `missingPhase` (a point without reactance, so magnitude alone never qualifies), `nonFinite`, `nonConvergence`, `nonPhysical`, `poorFit`. Limits: synthetic fixtures only, thresholds are unreviewed starting values, and no Moissl or Chamney equation is implemented, so no body composition is produced. Hardware integration is out of scope.

## Composition equation candidates (T011 preparation)

The candidates below document published equations and the status of standalone research implementations. Target inputs for impedance-based models: foot-to-foot electrodes, one impedance magnitude |Z| in ohm (not R and Xc), a frequency assumed to be 50 kHz but not confirmed, height, weight, age and sex. Each row was checked against the abstract or open full text at the linked DOI or PubMed record. Coefficients are given only where they were read from the primary source. Errors are quoted as the authors report them and are not accuracy claims for this scale.

Context: the 2024 systematic review by [Campa et al.](https://doi.org/10.1186/s12967-024-05272-x) (PMID [38812005](https://pubmed.ncbi.nlm.nih.gov/38812005/)) retrieved 106 equations from criterion methods. 86 used foot-to-hand and 20 segmental technology. None used leg-to-leg. No foot-to-foot equation therefore meets that review's inclusion standard, and every candidate below needs local validation.

| Candidate | Population, n | Path, device, reference | Frequency | Signal | Equation and units | Reported error | Verdict |
|---|---|---|---|---|---|---|---|
| [Wu et al. 2015](https://doi.org/10.1186/s12937-015-0041-0), Nutr J 14:52, PMID [25986468](https://pubmed.ncbi.nlm.nih.gov/25986468/) | Healthy Taiwanese adults and adolescents, n = 554 (257 F, 297 M), 16–75 y, BMI 15.8–43.1 kg/m² | Foot-to-foot, four stainless steel foot electrodes (Omron HBF-361 platform) wired to a Bodystat QuadScan 4000. Reference DXA (Lunar Prodigy). | 50 kHz | \|Z\| (authors chose h²/Z over R or Xc) | FFM (kg) = 13.055 + 0.204 × weight (kg) + 0.394 × height²/Z − 0.136 × age (y) + 8.125 × sex (F = 0, M = 1). Z in ohm. Height in cm: Table 1 reports h²/Z in cm²/ohm. Equation is Table 3 (2). Population: 'healthy Asian individuals'. | r² = 0.92, SEE = 3.17 kg (all subjects). Double cross-validation LOA −6.46 to 6.38 kg and −6.21 to 6.31 kg. Bias by fat level from −2.6 to 2.1 kg. | Conditionally compatible. T005 must confirm 50 kHz and that the Xiaomi value is \|Z\| in ohm. The height unit must be confirmed. Population is Asian, so fit to the user is unknown. |
| [Jebb et al. 2000](https://doi.org/10.1017/S0007114500000155), Br J Nutr 83:115–122, PMID [10743490](https://pubmed.ncbi.nlm.nih.gov/10743490/) | UK adults, n = 205 (104 M, 101 F), 16–78 y, BMI 16–41 kg/m². Study sponsored by Tanita. | Foot-to-foot, Tanita-305 metal sole plates, standing. Reference four-compartment model (density, deuterium TBW, DXA). | Not stated in the paper | \|Z\| ("measured impedance", ohm) | % body fat = −156.1 − 89.1 ln(height) + 45.6 ln(weight) + 0.120 × age + 0.0494 × Z + 19.6 ln(height) for females only. Text states height in cm, weight in kg, age in years. | Test set residual SD 4.8 % (men) and 3.3 % (women), mean residual +0.3 % and +1.5 %. Whole data set adjusted R² 84.9 %, RSD 4.1 %. | Conditionally compatible. The printed units are inconsistent: with height in cm the result is strongly negative, and only metres gives plausible values. Resolve this from an erratum or the authors before use. The simplified ln(BMI) form printed alongside could not be reproduced and is excluded. T005 must confirm frequency and \|Z\|. |
| [Nuñez et al. 1997](https://doi.org/10.1097/00005768-199704000-00015), Med Sci Sports Exerc 29:524–531, PMID [9107636](https://pubmed.ncbi.nlm.nih.gov/9107636/) | Healthy adults. TBW n = 144 (³H₂O dilution), FFM n = 231 (underwater weighing and DXA) | Leg-to-leg, stainless steel pressure-contact foot pads in a digital scale. Pad impedance was about 15 Ω higher than gel electrodes (526 ± 56 vs 511 ± 59 Ω). | 50 kHz | \|Z\| (H²/Z) | Coefficients not verified: full text not accessible. The abstract says the models need age, gender and waist/hip circumference ratio besides H²/Z. | Abstract reports only that r and SEE became similar to arm-to-leg BIA once the covariates were added. | Incompatible as specified: waist/hip ratio is not a scale or profile input. Revisit only if the full text is read and a waist/hip input is accepted. |
| [Bousbiat et al. 2011](https://doi.org/10.1007/s11517-011-0827-y), Med Biol Eng Comput 49:1329–1336, PMID [21915720](https://pubmed.ncbi.nlm.nih.gov/21915720/) | Healthy adults, development n = 170, validation n = 86 | Foot-to-foot (R₃₄) and hand-to-foot (R₁₃) on a Tefal prototype. Reference DXA. | Not stated in abstract | R | Six FFM regressions per sex. Coefficients not verified. | None of the equations differed significantly from DXA (paired t-tests). No SEE in abstract. | Incompatible: needs resistance, and magnitude never satisfies resistance. |
| [Jaffrin & Moreno 2008](https://doi.org/10.1016/j.medengphy.2007.05.009), Med Eng Phys 30:483–489, PMID [17629537](https://pubmed.ncbi.nlm.nih.gov/17629537/) | Caucasian adults, n = 57, then a second cohort with deuterium dilution | Foot-to-foot Tefal Bodymaster Vision (square wave), calibrated against a Xitron Hydra 4200 using BIS | High-frequency value equivalent to about 100 kHz | R(hf) through a spectroscopy-derived method | TBW method, not a single regression. Not reproduced. | TBW vs dilution −0.38 ± 2.27 L (men), −0.72 ± 2.37 L (women) | Incompatible: needs a square-wave high-frequency resistance and a spectroscopy calibration, not 50 kHz \|Z\|. |
| [Xie et al. 1999](https://doi.org/10.1038/sj.ijo.0801034), Int J Obes 23:1079–1084, PMID [10557029](https://pubmed.ncbi.nlm.nih.gov/10557029/) | Postmenopausal women, n = 124, 51–63 y | Leg-to-leg BIA vs DXA | Not stated in abstract | \|Z\| (Ht²/Z) | No new equation. Manufacturer output validated. | Ht²/Z vs DXA FFM r = 0.66. FM overestimated by 3.1 kg and FFM underestimated by 2.7 kg. | Not a candidate: evidence of manufacturer bias only. |
| [Bell et al. 1998](https://doi.org/10.1038/sj.ejcn.1600661), Eur J Clin Nutr 52:856–859, PMID [9846601](https://pubmed.ncbi.nlm.nih.gov/9846601/) | Adults, n = 57 (29 M, 28 F), 19–56 y | Foot-to-foot Tanita TBF 305 vs deuterium dilution | Not stated in abstract | \|Z\| | TBW. No coefficients in abstract. | Mean difference 0.71 (unit not given in abstract). TBW increasingly underestimated as body water rises. | Not a candidate: no verified equation. Evidence that foot-to-foot TBW error grows with body water. |
| [Tyrrell et al. 2001](https://doi.org/10.1038/sj.ijo.0801531), Int J Obes 25:273–278, PMID [11410831](https://pubmed.ncbi.nlm.nih.gov/11410831/) | European, Māori and Pacific Island children, n = 82, 4.9–10.9 y | Foot-to-foot vs DXA | Not stated in abstract | \|Z\| | Population-specific FFM equation. Coefficients not verified. | FFM underestimated by 0.75 kg, %BF overestimated by 2.53 % | Incompatible: children only. V1 profiles are adults. |
| [Kyle et al. 2001](https://doi.org/10.1016/s0899-9007(00)00553-0), Nutrition 17:248–253, PMID [11312069](https://pubmed.ncbi.nlm.nih.gov/11312069/) | Healthy white adults, n = 343, 20–94 y, BMI 17.0–33.8 kg/m² | Hand-to-foot, Xitron 4000B. Reference DXA. | 50 kHz (registry entry) | R and Xc | FFM = −4.104 + 0.518 × height²/R + 0.231 × weight + 0.130 × Xc + 4.229 × sex (M = 1) | SEE 1.72 kg, r = 0.986 | Incompatible: hand-to-foot path and needs R and Xc. Already blocked in the registry. |
| [Sun et al. 2003](https://doi.org/10.1093/ajcn/77.2.331), Am J Clin Nutr 77:331–340, PMID [12540391](https://pubmed.ncbi.nlm.nih.gov/12540391/) | White and black, n = 1829, 12–94 y, multicomponent reference | Whole-body tetrapolar BIA. Hand-to-foot per the plan. The electrode path was not checked in an accessible source in this review. | Not stated in abstract | R (stature²/resistance) | Sex-specific TBW and FFM. Coefficients not verified. | RMSE FFM 3.9 kg (M), 2.9 kg (F). TBW 3.8 L and 2.6 L. | Incompatible: hand-to-foot path and needs resistance. |
| Watson PE, Watson ID, Batt RD. Total body water volumes for adult males and females estimated from simple anthropometric measurements. Am J Clin Nutr. 1980, 33(1), 27–39. [10.1093/ajcn/33.1.27](https://doi.org/10.1093/ajcn/33.1.27) | 458 adult men and 265 adult women from published dilution studies. The implementation requires age ≥18 y. | Anthropometry with dilution measurements as the reference | N/A | Age (y), height (cm), weight (kg) and sex | TBW (L) = 2.447 − 0.09516 × age + 0.1074 × height + 0.3362 × weight for men. TBW (L) = −2.097 + 0.1069 × height + 0.2466 × weight for women. The standalone function returns kg using an assumed water density of 1 kg/L. | See publication | Standalone anthropometric estimate. Unverified with Mi Scale 2 data. |
| Janssen I, Heymsfield SB, Baumgartner RN, Ross R. Estimation of skeletal muscle mass by bioelectrical impedance analysis. J Appl Physiol. 2000, 89(2), 465–471. [10.1152/jappl.2000.89.2.465](https://doi.org/10.1152/jappl.2000.89.2.465) | 388 multiethnic adults aged 18–86 y. Reference whole-body MRI. | Hand-to-foot BIA using an RJL Systems 101B | 50 kHz | Resistance R (Ω), height (cm), age (y) and sex (male = 1, female = 0) | Skeletal muscle mass (kg) = 0.401 × height²/R + 3.825 × sex − 0.071 × age + 5.102. | r² = 0.86, SEE 2.7 kg (9%). Underestimated skeletal muscle in Asian participants. | Standalone estimate. Passing Mi Scale 2 magnitude as R is an unverified substitution. |
| Mifflin MD, St Jeor ST, Hill LA, Scott BJ, Daugherty SA, Koh YO. A new predictive equation for resting energy expenditure in healthy individuals. Am J Clin Nutr. 1990, 51(2), 241–247. [10.1093/ajcn/51.2.241](https://doi.org/10.1093/ajcn/51.2.241) | Healthy adults aged 19–78 y | Anthropometry with indirect calorimetry as the reference | N/A | Weight (kg), height (cm), age (y) and sex | REE (kcal/day) = 10 × weight + 6.25 × height − 5 × age + 5 for men or − 161 for women. | See publication | Standalone anthropometric estimate without impedance input. |
| Lemmens HJ, Brodsky JB, Bernstein DP. Estimating ideal body weight—a new formula. Obes Surg. 2005, 15(7), 1082–1083. [10.1381/0960892054621350](https://doi.org/10.1381/0960892054621350) | Adults | Height-based comparison with published reference-weight formulas | N/A | Height (cm) | Reference weight (kg) = 22 kg/m² × (height in cm / 100)². | N/A | Standalone population convention. It has no role as an individual weight target. |

The Mi Scale 2 reports foot-to-foot single-frequency impedance magnitude. Janssen was developed with hand-to-foot resistance at 50 kHz. Using scale magnitude in the standalone Janssen function yields an unverified result and does not establish signal compatibility. Watson uses anthropometry alone and also has no validation with this device. Body water and muscle mass stay unavailable in the output catalog.

### Recommendation

1. Implement Wu 2015 fat-free mass first, once T005 confirms 50 kHz and that bytes 9–10 carry |Z| in ohm, and T009 maps the Zepp metrics. It is the only candidate here with every coefficient read from open full text, a foot-to-foot 50 kHz magnitude input and a reported SEE (3.17 kg). Fat mass (kg) = weight − FFM and body fat % = 100 × fat mass / weight from the same session would be a separately versioned derivation. Register it with its population (healthy Taiwanese, 16–75 y, BMI 15.8–43.1 kg/m²) and refuse inputs outside those ranges.
2. Consider Jebb 2000 body fat % second, only after the height-unit inconsistency is resolved from the source. It has a four-compartment reference but no stated frequency.

Neither equation was developed on a Xiaomi scale. Electrode area, contact pressure and the analyser circuit can shift measured impedance: Nuñez reports about 15 Ω between pad and gel electrodes. The coefficients are therefore not known to transfer.

### Validation needed before enabling

Under [VALIDATION.md](VALIDATION.md):

- Signal gate (T005): confirm on the device that the frequency is 50 kHz and the value is |Z| in ohm. Until then the registry requirement must not be met, and the model returns its restriction.
- Numerical fixtures: independent synthetic cases recomputed from the published equation outside Swift. Python versus Swift parity at 1e-9, as for BMI v1. Boundary cases at and beyond the development ranges for age, BMI, height and impedance must return unavailable with a reason. Missing profile, missing impedance and magnitude-only rejection need tests too.
- Repeatability: within-condition SD and CV of the estimate under stable conditions (T016 harness). Repeatability alone does not establish accuracy.
- Accuracy: only against an independent reference such as DXA or a four-compartment model, paired within 300 s where feasible, with temporal holdout and at least 10 eligible holdout pairs. Fewer pairs yields `inconclusive: insufficient reference`. Report bias with its 95 % interval, MAE and coverage. Agreement with Zepp is not accuracy.
- Evidence record: population, units, reference method, reported SEE or LOA and licensing in the registry entry. The model starts `unverified` and is versioned.

Enabling impedance-based candidates in the app requires T005 confirmation of frequency and magnitude, T009 mapping of the Zepp metrics, passing fixtures and recorded evidence. Until then every composition output except BMI stays unavailable with reasons.

## Zepp metric mapping (T009)

### Zepp Life metrics observed (Mi Body Composition Scale 2, 2026-12-25)

Values were viewed locally and are not recorded. This table lists metric definitions, units and status only.

| Zepp metric | Unit | What it represents | SomaFuse status | Reason or source |
| --- | --- | --- | --- | --- |
| Weight | kg | Body mass measured by the scale. | Shown. | Measured by the scale; no equation. |
| BMI | kg/m² | Weight divided by height squared. | Verified; shown in Lab. | BMI v1 model; height from profile. |
| Body fat | % | Fat share of body weight, derived from fat-free mass. | Planned, unverified. | Fat-free mass via [Wu et al. 2015](https://doi.org/10.1186/s12937-015-0041-0). Needs age and sex. |
| Muscle | kg | Zepp's value appears to be lean or fat-free mass minus bone, not skeletal muscle. | Planned as Janssen 2000 skeletal muscle mass, unverified. A different quantity, expected to read about half of Zepp's value. Never present them as the same. | [Janssen et al. 2000](https://doi.org/10.1152/jappl.2000.89.2.465) estimates skeletal muscle. Zepp's definition is not published. |
| Water | % | Total body water as a share of body weight. | Planned, unverified. | [Watson et al. 1980](https://doi.org/10.1093/ajcn/33.1.27) total body water expressed as % of weight. |
| Protein | % | Protein share of body mass. | Not supported. | No published equation for this device. |
| Basal metabolism | kcal | Resting energy expenditure. | Planned, unverified. | Mifflin–St Jeor 1990 resting energy equation. |
| Visceral fat | level | Visceral fat index. | Not supported. | Proprietary index; no published equation. |
| Bone mass | kg | Mineral mass of bone. | Not supported. | No published equation for foot-to-foot single-frequency BIA. |
| Body age | years | Age-equivalent comparison. | Not supported. | Proprietary. |
| Ideal weight | kg | Reference weight. | Planned as a reference weight at BMI 22 (Lemmens 2005), shown as a population convention, not a target. | Lemmens 2005 BMI 22 convention. |
| Body score and body type | score and category | Composite of body metrics. | Not supported. | Proprietary composite. |

## Fusion

Start with context flags and matched comparisons. Keep the scale baseline visible. Use the [validation protocol](VALIDATION.md) to evaluate calibration and any deterministic context rule. No learning algorithms. A closer match to Zepp establishes agreement only.

## Impedance plausibility gate

Impedance-based entries refuse |Z| outside 200–1200 Ω with the restriction `implausibleImpedance` ("impedance outside plausible range"). The idea comes from MyOhm's gates. The threshold is chosen independently of MyOhm and is not taken from any published equation.
