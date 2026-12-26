#if canImport(CoreBluetooth)
@preconcurrency import CoreBluetooth
import Foundation
import Synchronization

public final class CoreBluetoothScanner: NSObject, AdvertisementScanner, CBCentralManagerDelegate, @unchecked Sendable {
    private struct State {
        var manager: CBCentralManager?
        var waiting: CheckedContinuation<ScanStart, Never>?
        var sink: AsyncStream<ScanEvent>.Continuation?
        var stream: AsyncStream<ScanEvent>?
    }

    private static var bodyComposition: CBUUID { CBUUID(string: "181B") }
    private let queue = DispatchQueue(label: "SomaFuse.scanner")
    private let state = Mutex(State())

    public override init() { super.init() }

    public func start() async -> ScanStart {
        await withCheckedContinuation { continuation in
            let manager: CBCentralManager? = state.withLock { state in
                guard state.manager == nil else { return nil }
                let (stream, sink) = AsyncStream<ScanEvent>.makeStream(bufferingPolicy: .bufferingNewest(64))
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
        let action: StateAction = state.withLock { state in
            guard state.manager === central else { return .none }
            guard let waiting = state.waiting else {
                guard let failure = Self.failure(for: central.state), let sink = state.sink else { return .none }
                return .end(sink, failure)
            }
            switch central.state {
            case .unknown, .resetting: return .none
            case .poweredOn:
                guard let stream = state.stream else { return .none }
                central.scanForPeripherals(
                    withServices: [Self.bodyComposition],
                    options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
                state.waiting = nil
                return .begin(waiting, .scanning(stream))
            case .unauthorized:
                state.waiting = nil
                return .begin(waiting, .permissionDenied)
            case .poweredOff:
                state.waiting = nil
                return .begin(waiting, .bluetoothOff)
            case .unsupported:
                state.waiting = nil
                return .begin(waiting, .unsupported)
            @unknown default:
                state.waiting = nil
                return .begin(waiting, .unsupported)
            }
        }
        switch action {
        case .none: break
        case .begin(let waiting, let result): waiting.resume(returning: result)
        case .end(let sink, let failure):
            sink.yield(.stopped(failure))
            sink.finish()
        }
    }

    private enum StateAction {
        case none
        case begin(CheckedContinuation<ScanStart, Never>, ScanStart)
        case end(AsyncStream<ScanEvent>.Continuation, SessionFailure)
    }

    private static func failure(for state: CBManagerState) -> SessionFailure? {
        switch state {
        case .unauthorized: .permissionDenied
        case .poweredOff, .resetting: .bluetoothOff
        case .unsupported: .unsupported
        default: nil
        }
    }

    public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        guard let services = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data],
              let data = services[Self.bodyComposition] else { return }
        #if DEBUG
        if ProcessInfo.processInfo.environment["SOMAFUSE_LOG_FRAMES"] == "1" {
            let time = Date().ISO8601Format(.init(includingFractionalSeconds: true))
            let bytes = data.map { String(format: "%02x", $0) }.joined(separator: " ")
            print("frame \(time) \(bytes)")
        }
        #endif
        _ = state.withLock { $0.sink }?.yield(.advertisement(sender: peripheral.identifier, [UInt8](data)))
    }
}
#endif
