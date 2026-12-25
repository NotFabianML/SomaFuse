# Planning decisions

| Decision | Rationale | Alternative considered |
|---|---|---|
| Foreground BLE first | A finite session supports ownership confirmation and reliable fixture comparison | Background automation adds ambiguity on shared scales |
| HealthKit via iPhone | Reads already available Watch context with scoped permission | A watch app adds another signing target and UI |
| Model capabilities | Input path and population affect validity | A universal equation risks unsupported results |
| Local GRDB | Explicit migrations and transactional history | Remote storage adds privacy and offline dependencies |
| Synthetic spectroscopy | Enables model tests without extra hardware | Shipping another adapter would exceed scope |

[Research references](../../RESEARCH.md) · [Device evidence needed](../../DEVICES.md) · [Validation](../../VALIDATION.md)
