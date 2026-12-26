import Foundation

public enum SessionState: String, Hashable, Sendable, Codable {
    case idle
    case scanning
    case candidate
    case stable
    case confirmed
    case timedOut
    case cancelled
    case failed
}

public struct DeviceClock: Hashable, Sendable, Codable {
    public enum Status: String, Hashable, Sendable, Codable {
        case trusted
        case suspect
    }

    public let instant: Date
    public let status: Status

    public init(instant: Date, status: Status) {
        self.instant = instant
        self.status = status
    }
}

public struct CaptureTime: Hashable, Sendable, Codable {
    public static let offsetRange = -64_800...64_800

    public let instant: Date
    public let utcOffsetSeconds: Int
    public let deviceClock: DeviceClock?

    public init(instant: Date, utcOffsetSeconds: Int, deviceClock: DeviceClock? = nil) throws {
        guard Self.offsetRange.contains(utcOffsetSeconds) else { throw CoreError.invalidUtcOffset }
        self.instant = instant
        self.utcOffsetSeconds = utcOffsetSeconds
        self.deviceClock = deviceClock
    }

    private enum CodingKeys: String, CodingKey { case instant, utcOffsetSeconds, deviceClock }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            instant: container.decode(Date.self, forKey: .instant),
            utcOffsetSeconds: container.decode(Int.self, forKey: .utcOffsetSeconds),
            deviceClock: container.decodeIfPresent(DeviceClock.self, forKey: .deviceClock)
        )
    }
}

public struct Session: Hashable, Sendable, Codable, Identifiable {
    public let id: UUID
    public let time: CaptureTime
    public let state: SessionState

    public init(id: UUID, time: CaptureTime, state: SessionState) {
        self.id = id
        self.time = time
        self.state = state
    }
}
