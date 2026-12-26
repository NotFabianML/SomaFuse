import Foundation
import SomaFuseCore
import SomaFuseXiaomi

public struct Candidate: Hashable, Sendable {
    public let weight: Double
    public let unit: MeasurementUnit
    public let impedanceOhms: Double?
    public let deviceClock: SomaFuseXiaomi.DeviceClock
    public let sender: UUID

    public init(weight: Double, unit: MeasurementUnit, impedanceOhms: Double?, deviceClock: SomaFuseXiaomi.DeviceClock, sender: UUID) {
        self.weight = weight
        self.unit = unit
        self.impedanceOhms = impedanceOhms
        self.deviceClock = deviceClock
        self.sender = sender
    }
}

public enum SessionFailure: Hashable, Sendable {
    case permissionDenied
    case bluetoothOff
    case unsupported
    case timedOut
    case cancelled
}

public enum SessionProgress: Hashable, Sendable {
    case weighing(Double, MeasurementUnit)
    case locked(Candidate)
    case awaitingImpedance(Candidate)
}

public enum SessionOutcome: Hashable, Sendable {
    case candidate(Candidate)
    case failed(SessionFailure)
}
