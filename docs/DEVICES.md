# Device integration

## Xiaomi Mi Body Composition Scale 2

Verify XMTZC05HM against the physical label and record firmware when available. Never use the advertised name alone for identity. Start with foreground CoreBluetooth service data for 0x181B. The following is a working decoder hypothesis from [community research](https://github.com/ipanalytics/Xiaomi-Scale-Unlocked-Reverse-Engineering) and [Mi Scale 2 implementations](https://github.com/porelli/mi-scale-2). Validate on the target before enabling.

| Payload offset after service UUID | Interpretation to test |
|---|---|
| 0 | Unit flags, bit 0 lb, bit 4 jin, neither kg. Reject conflicting flags. |
| 1 | Bit 1 impedance available, 5 stable weight, 6 invalid clock, 7 removed |
| 2–8 | Device time. Keep acquisition time separately. |
| 9–10 | Little-endian impedance magnitude candidate in ohms |
| 11–12 | Little-endian weight. Divide by 200 for kg, 100 for lb or jin before conversion. |

Synthetic fixture (hex) `00 22 EA 07 01 02 08 00 00 E0 01 D4 30` predicts 62.50 kg and 480 Ω. Reject unexpected layouts. Treat zero, reserved values including FFFD/FFFE, and absent impedance flags as unavailable. Keep invalid device time separate from valid readings. Validate repeated adverts, weigh-off and a late impedance frame. Device timestamps alone cannot identify sessions.

Collect locally with consent. Compare the displayed unit and mass, wait for a settled reading, test weight-only and interrupted sessions, confirm ownership and record only redacted conclusions. No background guarantee.

## Apple Watch through iPhone

Use HealthKit queries for chosen workouts, steps, resting heart rate, HRV SDNN and sleep intervals. Preserve source and timestamps, distinguish overnight intervals from calendar days and avoid double-counting overlaps. Never convert missing readings to zero. Handle revocation and no samples identically in UI. The watch supplies context. It cannot supply missing scale phase information.

See [CoreBluetooth](https://developer.apple.com/documentation/corebluetooth), [HealthKit](https://developer.apple.com/documentation/healthkit) and [Apple Watch Series 10](https://support.apple.com/en-gb/121202). Additional hardware is community-extensible only.
