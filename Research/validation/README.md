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

## Fixture format

`sessions[]` entries: `id`, `timestamp` (`YYYY-MM-DDTHH:MM:SSZ`), `device` (nullable), optional `reference` with `reference_timestamp`, and `condition`. Optional `pairing_window_seconds` overrides the default of 300.
