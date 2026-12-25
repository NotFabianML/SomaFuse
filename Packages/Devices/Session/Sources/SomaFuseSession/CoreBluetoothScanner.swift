#if canImport(CoreBluetooth)
@preconcurrency import CoreBluetooth
import Synchronization

public final class CoreBluetoothScanner: NSObject, AdvertisementScanner, CBCentralManagerDelegate, @unchecked Sendable {
    private struct State {
        var manager: CBCentralManager?
        var waiting: CheckedContinuation<ScanStart, Never>?
        var sink: AsyncStream<[UInt8]>.Continuation?
        var stream: AsyncStream<[UInt8]>?
    }

    private static var bodyComposition: CBUUID { CBUUID(string: "181B") }
    private let queue = DispatchQueue(label: "SomaFuse.scanner")
    private let state = Mutex(State())

    public override init() { super.init() }

    public func start() async -> ScanStart {
        await withCheckedContinuation { continuation in
            let manager: CBCentralManager? = state.withLock { state in
                guard state.manager == nil else { return nil }
                let (stream, sink) = AsyncStream<[UInt8]>.makeStream(bufferingPolicy: .bufferingNewest(64))
                state.stream = stream
                state.sink = sink
                state.waiting = continuation
                let created = CBCentralManager(delegate: self, queue: queue, options: [CBCentralManagerOptionShowPowerAlertKey: false])
                state.manager = created
                return created
            }
            if manager == nil { continuation.resume(returning: .unsupported) }
        }
    }

    public func stop() {
        let (manager, sink, waiting) = state.withLock { state in
            defer { state = State() }
            return (state.manager, state.sink, state.waiting)
        }
        manager?.stopScan()
        manager?.delegate = nil
        sink?.finish()
        waiting?.resume(returning: .unsupported)
    }

    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let result: ScanStart?
        switch central.state {
        case .unknown, .resetting: result = nil
        case .unauthorized: result = .permissionDenied
        case .poweredOff: result = .bluetoothOff
        case .unsupported: result = .unsupported
        case .poweredOn:
            central.scanForPeripherals(
                withServices: [Self.bodyComposition],
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
            result = state.withLock { $0.stream.map(ScanStart.scanning) }
        @unknown default: result = .unsupported
        }
        guard let result else { return }
        state.withLock { state in
            defer { state.waiting = nil }
            return state.waiting
        }?.resume(returning: result)
    }

    public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        guard let services = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data],
              let data = services[Self.bodyComposition] else { return }
        _ = state.withLock { $0.sink }?.yield([UInt8](data))
    }
}
#endif
