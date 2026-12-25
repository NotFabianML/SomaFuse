import SomaFuseXiaomi

public struct MeasurementSession: Sendable {
    public static let defaultSettleWindow: Duration = .seconds(3)

    private let scanner: any AdvertisementScanner
    private let settleWindow: Duration

    public init(scanner: any AdvertisementScanner, settleWindow: Duration = MeasurementSession.defaultSettleWindow) {
        self.scanner = scanner
        self.settleWindow = settleWindow
    }

    public func run(timeout: Duration) async -> SessionOutcome {
        defer { scanner.stop() }
        guard !Task.isCancelled else { return .failed(.cancelled) }

        let payloads: AsyncStream<[UInt8]>
        switch await scanner.start() {
        case .scanning(let stream): payloads = stream
        case .permissionDenied: return .failed(.permissionDenied)
        case .bluetoothOff: return .failed(.bluetoothOff)
        case .unsupported: return .failed(.unsupported)
        }

        let (events, sink) = AsyncStream<Event>.makeStream()
        let pump = Task {
            for await payload in payloads { sink.yield(.payload(payload)) }
            sink.yield(.ended)
        }
        let deadline = Task {
            try? await Task.sleep(for: timeout)
            sink.yield(.deadline)
        }
        var settle: Task<Void, Never>?
        defer {
            pump.cancel()
            deadline.cancel()
            settle?.cancel()
        }

        return await withTaskCancellationHandler {
            var candidate: Candidate?
            for await event in events {
                switch event {
                case .cancelled: return .failed(.cancelled)
                case .deadline, .ended: return candidate.map(SessionOutcome.candidate) ?? .failed(.timedOut)
                case .settled: if let candidate { return .candidate(candidate) }
                case .payload(let bytes):
                    guard case .success(let frame) = MiScaleFrame.decode(bytes), frame.isStabilized else { continue }
                    if frame.isLoadRemoved {
                        guard var held = candidate else { continue }
                        held.absorb(frame)
                        return .candidate(held)
                    }
                    let merged = Candidate.merging(candidate, frame)
                    guard merged != candidate else { continue }
                    candidate = merged
                    settle?.cancel()
                    settle = Task {
                        try? await Task.sleep(for: settleWindow)
                        if !Task.isCancelled { sink.yield(.settled) }
                    }
                }
            }
            return .failed(.cancelled)
        } onCancel: {
            sink.yield(.cancelled)
        }
    }
}

private enum Event: Sendable {
    case payload([UInt8])
    case settled
    case deadline
    case ended
    case cancelled
}

private extension Candidate {
    static func merging(_ current: Candidate?, _ frame: MiScaleFrame) -> Candidate {
        guard var current, current.weight == frame.weight, current.unit == frame.unit else {
            return Candidate(
                weight: frame.weight, unit: frame.unit,
                impedanceOhms: frame.impedanceOhms, deviceClock: frame.deviceClock)
        }
        current.absorb(frame)
        return current
    }

    mutating func absorb(_ frame: MiScaleFrame) {
        guard weight == frame.weight, unit == frame.unit, impedanceOhms == nil else { return }
        self = Candidate(weight: weight, unit: unit, impedanceOhms: frame.impedanceOhms, deviceClock: deviceClock)
    }
}
