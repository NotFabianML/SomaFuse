import Foundation
import Synchronization
import SomaFuseXiaomi

public struct MeasurementSession: Sendable {
    public static let defaultSettleWindow: Duration = .seconds(3)
    public static let defaultImpedanceWindow: Duration = .seconds(30)

    private let scanner: any AdvertisementScanner
    private let settleWindow: Duration
    private let impedanceWindow: Duration

    public init(
        scanner: any AdvertisementScanner,
        settleWindow: Duration = MeasurementSession.defaultSettleWindow,
        impedanceWindow: Duration = MeasurementSession.defaultImpedanceWindow
    ) {
        self.scanner = scanner
        self.settleWindow = settleWindow
        self.impedanceWindow = impedanceWindow
    }

    public func run(timeout: Duration, progress: @escaping @Sendable (SessionProgress) -> Void = { _ in }) async -> SessionOutcome {
        let stopper = ScannerStopper(scanner)
        defer { stopper.stop() }
        guard !Task.isCancelled else { return .failed(.cancelled) }

        let clock = ContinuousClock()
        let end = clock.now + timeout
        let started = await withTaskCancellationHandler {
            await start(until: end, clock: clock, stopper: stopper)
        } onCancel: {
            stopper.stop()
        }
        guard !Task.isCancelled else { return .failed(.cancelled) }

        let payloads: AsyncStream<ScanEvent>
        switch started {
        case .none: return .failed(.timedOut)
        case .scanning(let stream)?: payloads = stream
        case .permissionDenied?: return .failed(.permissionDenied)
        case .bluetoothOff?: return .failed(.bluetoothOff)
        case .unsupported?: return .failed(.unsupported)
        }

        let (events, sink) = AsyncStream<Event>.makeStream()
        let pump = Task {
            for await event in payloads {
                switch event {
                case .advertisement(let sender, let payload): sink.yield(.payload(sender, payload))
                case .stopped(let failure): sink.yield(.scannerStopped(failure))
                }
            }
            sink.yield(.ended)
        }
        let deadline = Task {
            try? await Task.sleep(until: end, clock: clock)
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
            var lockedSender: UUID?
            var isWaitingForImpedance = false
            var generation = 0
            for await event in events {
                switch event {
                case .cancelled: return .failed(.cancelled)
                case .deadline, .ended: return candidate.map(SessionOutcome.candidate) ?? .failed(.timedOut)
                case .scannerStopped(let failure): return candidate.map(SessionOutcome.candidate) ?? .failed(failure)
                case .settled(let settledGeneration):
                    if settledGeneration == generation, let candidate { return .candidate(candidate) }
                case .payload(let sender, let bytes):
                    guard case .success(let frame) = MiScaleFrame.decode(bytes),
                          lockedSender == nil || lockedSender == sender else { continue }
                    guard frame.isStabilized else {
                        progress(.weighing(frame.weight, frame.unit))
                        continue
                    }
                    if frame.isLoadRemoved {
                        guard var held = candidate else { continue }
                        held.absorb(frame)
                        return .candidate(held)
                    }
                    let merged = Candidate.merging(candidate, frame, from: sender)
                    let candidateChanged = merged != candidate
                    let startsImpedanceWait = frame.isImpedancePending && merged.impedanceOhms == nil
                        && (candidateChanged || !isWaitingForImpedance)
                    guard candidateChanged || startsImpedanceWait else { continue }
                    lockedSender = sender
                    candidate = merged
                    isWaitingForImpedance = startsImpedanceWait
                    progress(isWaitingForImpedance ? .awaitingImpedance(merged) : .locked(merged))
                    let window = isWaitingForImpedance ? impedanceWindow : settleWindow
                    generation += 1
                    let current = generation
                    settle?.cancel()
                    settle = Task {
                        try? await Task.sleep(for: window)
                        if !Task.isCancelled { sink.yield(.settled(current)) }
                    }
                }
            }
            return .failed(.cancelled)
        } onCancel: {
            sink.yield(.cancelled)
        }
    }

    private func start(until end: ContinuousClock.Instant, clock: ContinuousClock, stopper: ScannerStopper) async -> ScanStart? {
        await withTaskGroup(of: ScanStart?.self) { group in
            group.addTask { await scanner.start() }
            group.addTask {
                try? await Task.sleep(until: end, clock: clock)
                return nil
            }
            let first = await group.next() ?? nil
            if first == nil { stopper.stop() }
            group.cancelAll()
            return first
        }
    }
}

private final class ScannerStopper: Sendable {
    private let scanner: any AdvertisementScanner
    private let stopped = Mutex(false)

    init(_ scanner: any AdvertisementScanner) { self.scanner = scanner }

    func stop() {
        let first = stopped.withLock { stopped in
            defer { stopped = true }
            return !stopped
        }
        if first { scanner.stop() }
    }
}

private enum Event: Sendable {
    case payload(UUID, [UInt8])
    case settled(Int)
    case deadline
    case ended
    case scannerStopped(SessionFailure)
    case cancelled
}

private extension Candidate {
    static func merging(_ current: Candidate?, _ frame: MiScaleFrame, from sender: UUID) -> Candidate {
        guard var current, current.weight == frame.weight, current.unit == frame.unit else {
            return Candidate(
                weight: frame.weight, unit: frame.unit,
                impedanceOhms: frame.impedanceOhms, deviceClock: frame.deviceClock, sender: sender)
        }
        current.absorb(frame)
        return current
    }

    mutating func absorb(_ frame: MiScaleFrame) {
        guard weight == frame.weight, unit == frame.unit, impedanceOhms == nil else { return }
        self = Candidate(weight: weight, unit: unit, impedanceOhms: frame.impedanceOhms, deviceClock: deviceClock, sender: sender)
    }
}
