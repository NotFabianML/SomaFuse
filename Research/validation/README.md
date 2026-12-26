# Validation harness

Offline Python 3 package for reproducible validation and paired comparisons. It is not part of the app. All fixtures are synthetic and labeled `"synthetic": true`; the loader rejects any fixture without that label. Never commit real health data here.

Dependencies: Python 3.9+ standard library only. `requirements.txt` pins nothing because nothing is installed.

## Run

From this directory:

```sh
python3 -m unittest discover -s tests -t .
python3 -m validation report fixtures/paired_sessions.json
python3 -m validation report fixtures/sparse_reference.json
python3 -m validation deidentify fixtures/paired_sessions.json
```

The report is deterministic JSON. Only the `holdout` section supports conclusions.

## Swift parity

`fixtures/bmi_cases.json` is shared with `Packages/Science/Registry/Tests/BodyMassIndexFixtureParityTests.swift`. Run `swift test --package-path Packages/Science` (with `DEVELOPER_DIR` set to full Xcode) to compare Swift BMI v1 with the same expected values within 1e-9.

`fixtures/wu_cases.json` holds synthetic Wu 2015 fat-free mass cases (kg, cm, years, ohm). `validation/wu.py` is an independent stdlib implementation. The unit test asserts agreement within 1e-9 with the Swift test values in `Packages/Science/Registry/Tests/WuFatFreeMassTests.swift` and refusals outside age 16-75 and BMI 15.8-43.1.

`fixtures/derived_composition_cases.json` checks the T011 derived outputs against the Swift registry and the independent Python reference in `validation/derived_composition.py`. The tolerance is 1e-9 kg for weight minus Wu fat-free mass and 1e-9 percentage points for fat mass and Watson body water as percentages of weight. Watson uses 1 kg per liter. The fixture checks the `estimate-below-zero` refusal for both fat outputs and confirms that Watson body water remains available when impedance is missing.

## Fixture format

`sessions[]` entries: `id`, `timestamp` (`YYYY-MM-DDTHH:MM:SSZ`), `device` (nullable), optional `reference` with `reference_timestamp`, and `condition`. Optional `pairing_window_seconds` overrides the default of 300.
