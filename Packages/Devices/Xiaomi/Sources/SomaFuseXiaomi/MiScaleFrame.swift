import Foundation
import SomaFuseCore

public enum MiScaleFrameError: Error, Hashable, Sendable {
    case truncated(count: Int)
    case oversized(count: Int)
    case conflictingUnits
    case invalidWeight
}

public enum DeviceClock: Hashable, Sendable {
    case trusted(DateComponents)
    case suspect
}

public struct MiScaleFrame: Hashable, Sendable {
    public static let length = 13

    public let weight: Double
    public let unit: MeasurementUnit
    public let isStabilized: Bool
    public let isLoadRemoved: Bool
    public let isImpedancePending: Bool
    public let impedanceOhms: Double?
    public let deviceClock: DeviceClock

    public static func decode(_ bytes: [UInt8]) -> Result<MiScaleFrame, MiScaleFrameError> {
        guard bytes.count >= length else { return .failure(.truncated(count: bytes.count)) }
        guard bytes.count == length else { return .failure(.oversized(count: bytes.count)) }

        let pounds = bytes[0] & 0x01 != 0
        let jin = bytes[0] & 0x10 != 0
        guard !(pounds && jin) else { return .failure(.conflictingUnits) }

        let rawWeight = word(bytes, 11)
        guard rawWeight != 0, rawWeight < reserved else { return .failure(.invalidWeight) }

        let unit: MeasurementUnit = pounds ? .pound : jin ? .jin : .kilogram
        let divisor = unit == .kilogram ? 200.0 : 100.0
        let flags = bytes[1]
        let rawImpedance = word(bytes, 9)
        let impedance = flags & 0x02 != 0 && rawImpedance != 0 && rawImpedance < reserved ? Double(rawImpedance) : nil

        return .success(MiScaleFrame(
            weight: Double(rawWeight) / divisor,
            unit: unit,
            isStabilized: flags & 0x20 != 0,
            isLoadRemoved: flags & 0x80 != 0,
            isImpedancePending: rawImpedance == 0xFFFE && flags & 0x02 == 0,
            impedanceOhms: impedance,
            deviceClock: clock(bytes, flaggedInvalid: flags & 0x40 != 0)
        ))
    }

    private static let reserved = 0xFFF0

    private static func word(_ bytes: [UInt8], _ offset: Int) -> Int {
        Int(bytes[offset]) | Int(bytes[offset + 1]) << 8
    }

    private static func clock(_ bytes: [UInt8], flaggedInvalid: Bool) -> DeviceClock {
        guard !flaggedInvalid else { return .suspect }
        let components = DateComponents(
            year: word(bytes, 2), month: Int(bytes[4]), day: Int(bytes[5]),
            hour: Int(bytes[6]), minute: Int(bytes[7]), second: Int(bytes[8]))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        guard (2001...2099).contains(word(bytes, 2)), components.isValidDate(in: calendar) else { return .suspect }
        return .trusted(components)
    }
}
