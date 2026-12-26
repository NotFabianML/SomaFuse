# Device integration

## Xiaomi Mi Body Composition Scale 2

For simulator work, use the [Debug fake scale](specs/001-personal-alpha/quickstart.md#simulator-verification).

Verify XMTZC05HM against the physical label and record firmware when available. Never use the advertised name alone for identity. Start with foreground CoreBluetooth service data for 0x181B. The following is a working decoder hypothesis from [community research](https://github.com/ipanalytics/Xiaomi-Scale-Unlocked-Reverse-Engineering) and [Mi Scale 2 implementations](https://github.com/porelli/mi-scale-2). Validate on the target before enabling.

| Payload offset after service UUID | Interpretation to test |
|---|---|
| 0 | Unit flags, bit 0 lb, bit 4 jin, neither kg. Reject conflicting flags. |
| 1 | Bit 1 impedance available, 5 stable weight, 6 invalid clock, 7 removed |
| 2–8 | Device time. Keep acquisition time separately. |
| 9–10 | Little-endian impedance magnitude candidate in ohms |
| 11–12 | Little-endian weight. Divide by 200 for kg, 100 for lb or jin before conversion. |

Synthetic fixture (hex) `00 22 EA 07 01 02 08 00 00 E0 01 D4 30` predicts 62.50 kg and 480 Ω. Reject unexpected layouts. Treat zero, reserved values including FFFD/FFFE, and absent impedance flags as unavailable. Keep invalid device time separate from valid readings. Validate repeated adverts, weigh-off and a late impedance frame. Device timestamps alone cannot identify sessions.

## Documented frame layout (unconfirmed, T006)

`Packages/Devices/Xiaomi` decodes the 13-byte 0x181B service data below. Every row is public documentation, not observed on the target. T005 owns confirmation. openScale is GPL v3, so only its documented facts are used and no code was copied.

| Fact | Source |
|---|---|
| Advertisement only, no pairing. Service 0x181B, 13-byte payload. Bytes 2–8 are the timestamp, 9–10 impedance (LE16, 0xFFFD failed, 0xFFFE measuring), 11–12 weight (LE16). | [mi-scale-2](https://github.com/porelli/mi-scale-2) |
| Byte 0 bit 0 is pounds. Byte 1 bit 1 impedance, bit 5 weight stabilized, bit 7 user stepped off. Weight divisor 200 for kg, 100 for lb and jin. 0xFFF0 is an overload sentinel. Bytes 2–8 may be wrong (year 2000) when the clock was never set. | [mi-scale-2 protocol notes](https://github.com/porelli/mi-scale-2/blob/main/docs/ble-protocol.md) |
| Flag masks 0x02 impedance, 0x20 stabilized, 0x80 load removed. Year LE16, then month, day, hour, minute, second. Impedance 0xFFFD means absent. Kilogram divisor 200. Describes the earlier body composition model. | [Xiaomi-Scale-Unlocked-Reverse-Engineering](https://github.com/ipanalytics/Xiaomi-Scale-Unlocked-Reverse-Engineering) |
| Single magnitude measured at 50 kHz, no phase, from firmware static analysis. | [openScale issue 1589](https://github.com/oliexdev/openScale/issues/1589) |
| Body Composition service is 0x181B. | [Bluetooth SIG assigned numbers](https://www.bluetooth.com/specifications/assigned-numbers/) |

Decoder choices:

- Byte 0 bit 4 is jin. Bits 0 and 4 together are rejected as `conflictingUnits`. The sources disagree here: the protocol notes list bit 4 as an extra unit bit and bit 6 of byte 1 as jin or history.
- Byte 1 bit 6 flags an invalid clock. No source confirms it. The clock is also suspect when the year is outside 2001–2099 or the date is not a valid calendar date. A suspect clock never fails the frame.
- Impedance is nil when the flag is clear, the value is 0 or the value is 0xFFF0 or above.
- Weight 0 or 0xFFF0 and above is `invalidWeight`. Other lengths than 13 are `truncated` or `oversized`.
- Observations are produced only for stabilized frames with the load present. Late impedance arrives as a later frame with the same weight, and merging is T007.
- The capability descriptor declares foot-to-foot, magnitude only and unknown frequency. Unverified Lab estimates that require a specific frequency can proceed under the recorded 50 kHz assumption.

T005 must confirm on the real device:

1. Label and model XMTZC05HM, plus firmware.
2. That service data is 13 bytes and arrives without pairing.
3. Unit bits for kg, lb and jin against the display, including whether bit 4 or byte 1 bit 6 means jin.
4. Flag transitions during step-on, settling, stable, impedance arrival and step-off.
5. Whether byte 1 bit 6 means invalid clock, and what the scale sends with an unset clock.
6. Divisors per unit by comparing display and decoded mass.
7. Impedance sentinels, valid range and the order of weight and impedance frames.
8. Whether a load-removed frame repeats the last weight.
9. Measurement frequency and electrode path.

Collect locally with consent. Compare the displayed unit and mass, wait for a settled reading, test weight-only and interrupted sessions, confirm ownership and record only redacted conclusions. No background guarantee.

### Observed on a physical scale (2026-12-25)

- Byte 0 was `0x02` for kg. In byte 1, `0x20` marks stable weight.
- The impedance word is `0xFFFE` while the scale measures impedance.
- The final frame has byte 1 set to `0xA6`. It carries impedance about 15–20 s after the weight settles and also marks the load as removed.
- The scale rebroadcasts the previous result at scan start.

The `observedWeighIn` test fixtures follow the observed 13-byte `0x181B` layout. They cover unstable (`0x04`), settled (`0x24` with impedance word `0x0000`), measuring (`0x24` with `0xFFFE`), final (`0xA6` with impedance), and a rebroadcast of an earlier final frame. All fixture weights, impedance readings, and timestamps are synthetic. No real measurement values were recorded in the fixtures or this guide.

## Frame capture (Debug only)

Launch the Debug build on the phone and start a scale weigh-in:

```sh
xcrun devicectl device process launch --console --environment-variables '{"SOMAFUSE_LOG_FRAMES":"1"}' --device <device> <bundle id>
```

Captured frames contain body weight. Keep them local and never commit them. Derive synthetic fixtures only by replacing the mass bytes and timestamps.

## Foreground session (T007)

`Packages/Devices/Session` runs one foreground scan for service data 0x181B through `CoreBluetoothScanner`, behind the `AdvertisementScanner` protocol. `MeasurementSession.run(timeout:)` returns one `Candidate` (weight, unit, optional impedance, device clock) or a failure: `permissionDenied`, `bluetoothOff`, `unsupported`, `timedOut`, `cancelled`.

- Only stabilized frames count. Undecodable frames are skipped. Load-removed frames before a stabilized frame are ignored.
- A repeated frame with the same weight and unit changes nothing. A later frame with impedance attaches to the same candidate. A different weight replaces the candidate.
- The candidate is final on the first load-removed frame after a stabilized one, or 3 s after the candidate last changed. A stable, load-present frame that signals pending impedance starts a 30 s window for a weight-only candidate. Repeated pending frames for the same candidate do not extend that window. A candidate can finish with weight only.
- If the timeout expires first, an existing candidate is returned. Without one the result is `timedOut`. The caller chooses the timeout.
- `scanner.stop()` runs once on every exit path, and the scanner never stores peripheral identifiers. Starting the scan is cancellable and bound by the same timeout, so Bluetooth stuck in unknown or resetting ends as `cancelled` or `timedOut`.
- The scanner stream carries `ScanEvent`: advertisements, or a final `stopped` reason. Bluetooth turned off, resetting or unauthorized mid-scan returns `bluetoothOff` or `permissionDenied` at once, or the existing candidate. A settle timer from an older candidate cannot end the window for a newer weight.
- The scan needs no background mode. The app declares `NSBluetoothAlwaysUsageDescription` in English and Spanish. Today runs the session for 60 s while the weigh-in sheet is open and cancels it on dismissal. The app saves a candidate only after the user confirms "This reading is mine". It uses the phone time and time zone, not the device clock.

## Apple Watch through iPhone

Use HealthKit queries for chosen workouts, steps, resting heart rate, HRV SDNN and sleep intervals. Preserve source and timestamps, distinguish overnight intervals from calendar days and avoid double-counting overlaps. Never convert missing readings to zero. Handle revocation and no samples identically in UI. The watch supplies context. It cannot supply missing scale phase information.

See [CoreBluetooth](https://developer.apple.com/documentation/corebluetooth), [HealthKit](https://developer.apple.com/documentation/healthkit) and [Apple Watch Series 10](https://support.apple.com/en-gb/121202). Additional hardware is community-extensible only.
