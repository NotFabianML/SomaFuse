# Measurement and research scope

## What the scale can support

Treat the Xiaomi as foot-to-foot with a single magnitude signal, pending [device verification](DEVICES.md). The working frequency assumption is 50 kHz [based on community investigation](https://github.com/oliexdev/openScale/issues/1589). Magnitude alone cannot uniquely determine resistance and reactance. Record the signal type explicitly.

[Xiaomi lists 13 outputs](https://www.mi.com/ar/product/mi-body-composition-scale-2/). The specific Zepp version, region and units must be compared locally. The table defines V1 coverage and research work. No proprietary formula parity is assumed.

| Output | Planned treatment |
|---|---|
| Weight | Direct stabilized kg with display conversion |
| BMI | kg divided by squared height in metres, if valid |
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

## Fusion

Start with context flags and matched comparisons. Keep the scale baseline visible. Use the [validation protocol](VALIDATION.md) to evaluate calibration and any deterministic context rule. No learning algorithms. A closer match to Zepp establishes agreement only.
