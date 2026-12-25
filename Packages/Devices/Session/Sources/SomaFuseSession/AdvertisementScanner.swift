public enum ScanEvent: Sendable {
    case advertisement([UInt8])
    case stopped(SessionFailure)
}

public enum ScanStart: Sendable {
    case scanning(AsyncStream<ScanEvent>)
    case permissionDenied
    case bluetoothOff
    case unsupported
}

public protocol AdvertisementScanner: Sendable {
    func start() async -> ScanStart
    func stop()
}
