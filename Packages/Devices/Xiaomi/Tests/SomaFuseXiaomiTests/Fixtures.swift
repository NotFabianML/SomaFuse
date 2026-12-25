import Testing
import SomaFuseCore
import SomaFuseXiaomi

struct Fixture: Sendable, CustomTestStringConvertible {
    let name: String
    let hex: String
    let weight: Double
    let unit: MeasurementUnit
    let isStabilized: Bool
    let isLoadRemoved: Bool
    let impedanceOhms: Double?
    let clockIsTrusted: Bool

    var testDescription: String { name }
    var bytes: [UInt8] { Hex.bytes(hex) }
}

enum Hex {
    static func bytes(_ string: String) -> [UInt8] {
        string.split(separator: " ").map { UInt8($0, radix: 16)! }
    }
}

enum Fixtures {
    static let stableKg = Fixture(
        name: "stable kg with impedance", hex: "00 22 EA 07 01 02 08 00 00 E0 01 D4 30",
        weight: 62.5, unit: .kilogram, isStabilized: true, isLoadRemoved: false, impedanceOhms: 480, clockIsTrusted: true)
    static let stablePound = Fixture(
        name: "stable lb", hex: "01 22 EA 07 01 02 08 00 00 E0 01 1A 36",
        weight: 138.5, unit: .pound, isStabilized: true, isLoadRemoved: false, impedanceOhms: 480, clockIsTrusted: true)
    static let stableJin = Fixture(
        name: "stable jin", hex: "10 22 EA 07 01 02 08 00 00 E0 01 D4 30",
        weight: 125, unit: .jin, isStabilized: true, isLoadRemoved: false, impedanceOhms: 480, clockIsTrusted: true)
    static let weightOnly = Fixture(
        name: "missing impedance", hex: "00 20 EA 07 01 02 08 00 00 00 00 D4 30",
        weight: 62.5, unit: .kilogram, isStabilized: true, isLoadRemoved: false, impedanceOhms: nil, clockIsTrusted: true)
    static let impedanceSentinel = Fixture(
        name: "impedance flag with failed sentinel", hex: "00 22 EA 07 01 02 08 00 00 FD FF D4 30",
        weight: 62.5, unit: .kilogram, isStabilized: true, isLoadRemoved: false, impedanceOhms: nil, clockIsTrusted: true)
    static let yearZero = Fixture(
        name: "clock year 0", hex: "00 22 00 00 01 02 08 00 00 E0 01 D4 30",
        weight: 62.5, unit: .kilogram, isStabilized: true, isLoadRemoved: false, impedanceOhms: 480, clockIsTrusted: false)
    static let month13 = Fixture(
        name: "clock month 13", hex: "00 22 EA 07 0D 02 08 00 00 E0 01 D4 30",
        weight: 62.5, unit: .kilogram, isStabilized: true, isLoadRemoved: false, impedanceOhms: 480, clockIsTrusted: false)
    static let clockFlag = Fixture(
        name: "invalid clock flag", hex: "00 62 EA 07 01 02 08 00 00 E0 01 D4 30",
        weight: 62.5, unit: .kilogram, isStabilized: true, isLoadRemoved: false, impedanceOhms: 480, clockIsTrusted: false)
    static let removed = Fixture(
        name: "load removed", hex: "00 A2 EA 07 01 02 08 00 00 E0 01 D4 30",
        weight: 62.5, unit: .kilogram, isStabilized: true, isLoadRemoved: true, impedanceOhms: 480, clockIsTrusted: true)
    static let settling = Fixture(
        name: "not stabilized", hex: "00 00 EA 07 01 02 08 00 00 00 00 C8 30",
        weight: 62.44, unit: .kilogram, isStabilized: false, isLoadRemoved: false, impedanceOhms: nil, clockIsTrusted: true)

    static let decodable = [
        stableKg, stablePound, stableJin, weightOnly, impedanceSentinel,
        yearZero, month13, clockFlag, removed, settling
    ]

    static let observedWeighIn: [(fixture: Fixture, isImpedancePending: Bool)] = [
        (Fixture(
            name: "observed unstable", hex: "02 04 EA 07 01 01 08 00 00 00 00 B0 36",
            weight: 70, unit: .kilogram, isStabilized: false, isLoadRemoved: false, impedanceOhms: nil, clockIsTrusted: true), false),
        (Fixture(
            name: "observed stable without impedance", hex: "02 24 EA 07 01 01 08 00 03 00 00 B0 36",
            weight: 70, unit: .kilogram, isStabilized: true, isLoadRemoved: false, impedanceOhms: nil, clockIsTrusted: true), false),
        (Fixture(
            name: "observed impedance pending", hex: "02 24 EA 07 01 01 08 00 04 FE FF B0 36",
            weight: 70, unit: .kilogram, isStabilized: true, isLoadRemoved: false, impedanceOhms: nil, clockIsTrusted: true), true),
        (Fixture(
            name: "observed final with impedance", hex: "02 A6 EA 07 01 01 08 00 20 F4 01 B0 36",
            weight: 70, unit: .kilogram, isStabilized: true, isLoadRemoved: true, impedanceOhms: 500, clockIsTrusted: true), false),
        (Fixture(
            name: "observed rebroadcast of previous final", hex: "02 A6 EA 07 01 01 07 00 20 F4 01 B0 36",
            weight: 70, unit: .kilogram, isStabilized: true, isLoadRemoved: true, impedanceOhms: 500, clockIsTrusted: true), false)
    ]

    static let rejected: [(name: String, hex: String, error: MiScaleFrameError)] = [
        ("empty", "", .truncated(count: 0)),
        ("truncated by one byte", "00 22 EA 07 01 02 08 00 00 E0 01 D4", .truncated(count: 12)),
        ("oversized", "00 22 EA 07 01 02 08 00 00 E0 01 D4 30 00", .oversized(count: 14)),
        ("zero weight", "00 22 EA 07 01 02 08 00 00 E0 01 00 00", .invalidWeight),
        ("overload weight", "00 22 EA 07 01 02 08 00 00 E0 01 F0 FF", .invalidWeight),
        ("conflicting units", "11 22 EA 07 01 02 08 00 00 E0 01 D4 30", .conflictingUnits)
    ]

    static let lateWeightOnly = "00 20 EA 07 01 02 08 00 00 00 00 D4 30"
    static let lateWithImpedance = "00 22 EA 07 01 02 08 00 00 E0 01 D4 30"
}
