public enum ScanStart: Sendable {
    case scanning(AsyncStream<[UInt8]>)
    case permissionDenied
    case bluetoothOff
    case unsupported
}

public protocol AdvertisementScanner: Sendable {
    func start() async -> ScanStart
    func stop()
}
