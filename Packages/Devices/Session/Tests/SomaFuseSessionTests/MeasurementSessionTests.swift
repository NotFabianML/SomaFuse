import Foundation
import Synchronization
import Testing
import SomaFuseCore
import SomaFuseXiaomi
@testable import SomaFuseSession

final class FakeScanner: AdvertisementScanner {
    private let result: Mutex<ScanStart>
    private let stops = Mutex(0)
    private let sink: AsyncStream<ScanEvent>.Continuation?

    static let sender = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
    static let otherSender = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!

    var stopCount: Int { stops.withLock { $0 } }

    init(_ failure: ScanStart) {
        result = Mutex(failure)
        sink = nil
    }

    convenience init(frames: [String], keepOpen: Bool = true) {
        self.init(events: frames.map { .advertisement(sender: Self.sender, Self.bytes($0)) }, keepOpen: keepOpen)
    }

    init(events: [ScanEvent], keepOpen: Bool = true) {
        let (stream, sink) = AsyncStream<ScanEvent>.makeStream()
        events.forEach { sink.yield($0) }
        if !keepOpen { sink.finish() }
        result = Mutex(.scanning(stream))
        self.sink = sink
    }

    func start() async -> ScanStart { result.withLock { $0 } }
    func stop() { stops.withLock { $0 += 1 }; sink?.finish() }

    func send(_ frame: String) {
        sink?.yield(.advertisement(sender: Self.sender, Self.bytes(frame)))
    }

    static func bytes(_ hex: String) -> [UInt8] { hex.split(separator: " ").map { UInt8($0, radix: 16)! } }
}

final class HangingScanner: AdvertisementScanner {
    private struct State {
        var stops = 0
        var stopped = false
        var waiting: CheckedContinuation<ScanStart, Never>?
    }

    private let state = Mutex(State())

    var stopCount: Int { state.withLock { $0.stops } }

    func start() async -> ScanStart {
        await withCheckedContinuation { continuation in
            let alreadyStopped = state.withLock { state in
                if !state.stopped { state.waiting = continuation }
                return state.stopped
            }
            if alreadyStopped { continuation.resume(returning: .unsupported) }
        }
    }

    func stop() {
        let waiting = state.withLock { state in
            defer { state.waiting = nil }
            state.stops += 1
            state.stopped = true
            return state.waiting
        }
        waiting?.resume(returning: .unsupported)
    }
}

enum Frames {
    static let settling = "00 00 EA 07 01 02 08 00 00 00 00 C8 30"
    static let weightOnly = "00 20 EA 07 01 02 08 00 00 00 00 D4 30"
    static let withImpedance = "00 22 EA 07 01 02 08 00 00 E0 01 D4 30"
    static let removed = "00 A2 EA 07 01 02 08 00 00 E0 01 D4 30"
    static let stableKg = "02 24 EA 07 01 02 08 00 00 00 00 D4 30"
    static let impedancePending = "02 24 EA 07 01 02 08 00 00 FE FF D4 30"
    static let impedanceFinal = "02 A6 EA 07 01 02 08 00 00 F4 01 D4 30"
    static let garbage = "00 22 EA"
}

struct MeasurementSessionTests {
    private func session(_ scanner: FakeScanner) -> MeasurementSession {
        MeasurementSession(scanner: scanner, settleWindow: .milliseconds(30))
    }

    @Test(arguments: [
        (ScanStart.permissionDenied, SessionFailure.permissionDenied),
        (ScanStart.bluetoothOff, SessionFailure.bluetoothOff),
        (ScanStart.unsupported, SessionFailure.unsupported)
    ])
    func radioFailureStopsScanner(start: ScanStart, expected: SessionFailure) async {
        let scanner = FakeScanner(start)
        #expect(await session(scanner).run(timeout: .seconds(5)) == .failed(expected))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func timesOutWithoutStableFrame() async {
        let scanner = FakeScanner(frames: [Frames.settling, Frames.garbage])
        #expect(await session(scanner).run(timeout: .milliseconds(80)) == .failed(.timedOut))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func cancellationStopsScanner() async {
        let scanner = FakeScanner(frames: [Frames.settling])
        let task = Task { await session(scanner).run(timeout: .seconds(30)) }
        try? await Task.sleep(for: .milliseconds(50))
        task.cancel()
        #expect(await task.value == .failed(.cancelled))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func reportsLiveWeightLockAndImpedanceWait() async {
        let scanner = FakeScanner(frames: [Frames.settling, Frames.stableKg, Frames.impedancePending, Frames.impedanceFinal])
        let updates = Mutex<[SessionProgress]>([])
        _ = await session(scanner).run(timeout: .seconds(5)) { update in updates.withLock { $0.append(update) } }
        let reported = updates.withLock { $0 }
        #expect(reported.count == 3)
        #expect(reported.first == .weighing(62.44, .kilogram))
        guard reported.count == 3, case .locked = reported[1], case .awaitingImpedance = reported[2] else {
            Issue.record("unexpected progress: \(reported)"); return
        }
    }

    @Test
    func repeatFramesAndLateImpedanceMergeIntoOneCandidate() async throws {
        let scanner = FakeScanner(frames: [
            Frames.settling, Frames.weightOnly, Frames.garbage, Frames.weightOnly,
            Frames.withImpedance, Frames.withImpedance, Frames.removed
        ])
        let outcome = await session(scanner).run(timeout: .seconds(5))
        guard case .candidate(let candidate) = outcome else { Issue.record("no candidate: \(outcome)"); return }
        #expect(candidate.weight == 62.5)
        #expect(candidate.unit == .kilogram)
        #expect(candidate.impedanceOhms == 480)
        #expect(scanner.stopCount == 1)
    }

    @Test
    func framesFromOtherSendersAreIgnoredAfterLocking() async {
        let scanner = FakeScanner(events: [
            .advertisement(sender: FakeScanner.sender, FakeScanner.bytes(Frames.weightOnly)),
            .advertisement(sender: FakeScanner.otherSender, FakeScanner.bytes(Frames.withImpedance)),
            .advertisement(sender: FakeScanner.sender, FakeScanner.bytes(Frames.weightOnly))
        ])
        let outcome = await session(scanner).run(timeout: .seconds(5))
        #expect(outcome == .candidate(try! candidate(impedance: nil)))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func removedFrameFromOtherSenderDoesNotLockSession() async {
        let scanner = FakeScanner(events: [
            .advertisement(sender: FakeScanner.otherSender, FakeScanner.bytes(Frames.removed)),
            .advertisement(sender: FakeScanner.sender, FakeScanner.bytes(Frames.settling)),
            .advertisement(sender: FakeScanner.sender, FakeScanner.bytes(Frames.weightOnly)),
            .advertisement(sender: FakeScanner.sender, FakeScanner.bytes(Frames.withImpedance)),
            .advertisement(sender: FakeScanner.sender, FakeScanner.bytes(Frames.removed))
        ], keepOpen: false)
        let outcome = await session(scanner).run(timeout: .seconds(5))
        #expect(outcome == .candidate(try! candidate(impedance: 480)))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func weightOnlyCandidateFinishesAfterSettleWindow() async {
        let scanner = FakeScanner(frames: [Frames.weightOnly, Frames.weightOnly])
        let outcome = await session(scanner).run(timeout: .seconds(5))
        #expect(outcome == .candidate(try! candidate(impedance: nil)))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func lateImpedanceInsideSettleWindowIsAttached() async {
        let scanner = FakeScanner(frames: [Frames.weightOnly, Frames.withImpedance])
        let outcome = await session(scanner).run(timeout: .seconds(5))
        #expect(outcome == .candidate(try! candidate(impedance: 480)))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func pendingImpedanceWaitsForFinalFrame() async {
        let scanner = FakeScanner(frames: [Frames.impedanceFinal, Frames.stableKg, Frames.impedancePending])
        let measurement = MeasurementSession(
            scanner: scanner, settleWindow: .milliseconds(30), impedanceWindow: .milliseconds(500))
        let finalFrame = Task {
            try await Task.sleep(for: .milliseconds(100))
            scanner.send(Frames.impedanceFinal)
        }
        defer { finalFrame.cancel() }

        let outcome = await measurement.run(timeout: .seconds(2))
        #expect(outcome == .candidate(try! candidate(impedance: 500)))
        #expect(scanner.stopCount == 1)
    }

    @Test(arguments: [Duration.milliseconds(100), .seconds(2)])
    func pendingImpedanceReturnsWeightOnlyWhenTimeRunsOut(timeout: Duration) async {
        let scanner = FakeScanner(frames: [Frames.stableKg, Frames.impedancePending])
        let measurement = MeasurementSession(
            scanner: scanner, settleWindow: .milliseconds(30), impedanceWindow: .milliseconds(200))
        let clock = ContinuousClock()
        let start = clock.now
        let outcome = await measurement.run(timeout: timeout)
        #expect(start.duration(to: clock.now) >= min(timeout, .milliseconds(200)))
        #expect(outcome == .candidate(try! candidate(impedance: nil)))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func removedFrameBeforeStableFrameIsIgnored() async {
        let scanner = FakeScanner(frames: [Frames.removed])
        #expect(await session(scanner).run(timeout: .milliseconds(80)) == .failed(.timedOut))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func cancellationDuringStartReturnsCancelled() async {
        let scanner = HangingScanner()
        let task = Task { await MeasurementSession(scanner: scanner).run(timeout: .seconds(30)) }
        try? await Task.sleep(for: .milliseconds(50))
        task.cancel()
        #expect(await task.value == .failed(.cancelled))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func timeoutDuringStartReturnsTimedOut() async {
        let scanner = HangingScanner()
        #expect(await MeasurementSession(scanner: scanner).run(timeout: .milliseconds(80)) == .failed(.timedOut))
        #expect(scanner.stopCount == 1)
    }

    @Test
    func bluetoothTurnedOffMidScanReturnsBluetoothOff() async {
        let scanner = FakeScanner(events: [.advertisement(sender: FakeScanner.sender, FakeScanner.bytes(Frames.settling)), .stopped(.bluetoothOff)])
        #expect(await session(scanner).run(timeout: .seconds(5)) == .failed(.bluetoothOff))
        #expect(scanner.stopCount == 1)
    }

    private func candidate(impedance: Double?) throws -> Candidate {
        let frame = try MiScaleFrame.decode(FakeScanner.bytes(Frames.weightOnly)).get()
        return Candidate(weight: 62.5, unit: .kilogram, impedanceOhms: impedance, deviceClock: frame.deviceClock, sender: FakeScanner.sender)
    }
}
