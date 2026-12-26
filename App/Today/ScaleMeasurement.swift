import Foundation
import SomaFuseCore
import SomaFuseSession
import SomaFuseXiaomi

struct ScaleMeasurement: Hashable, Sendable {
    let value: Double
    let unit: MeasurementUnit
    let impedanceOhms: Double?
    let arrivedAt: Date
    let timeZone: TimeZone
    let sourceLabel: String
    private let sessionID: UUID
    private let observationIDs: [UUID]

    var weight: Measurement<UnitMass>? {
        unit.mass.map { Measurement(value: value, unit: $0) }
    }

    init(_ candidate: Candidate) {
        value = candidate.weight
        unit = candidate.unit
        impedanceOhms = candidate.impedanceOhms
        arrivedAt = .now
        timeZone = .current
        sourceLabel = "Mi Body Composition Scale 2 \(candidate.sender.uuidString.suffix(4))"
        sessionID = UUID()
        observationIDs = [UUID(), UUID()]
    }

    func confirmedReading() throws -> (session: Session, observations: [Observation]) {
        let instant = arrivedAt
        let time = try CaptureTime(instant: instant, utcOffsetSeconds: timeZone.secondsFromGMT(for: instant))
        let source = Source(
            provider: try Identifier(MiScaleCapabilities.provider),
            key: try Identifier("mi-body-composition-scale-2"),
            acquiredAt: instant,
            sampleID: nil
        )
        var ids = observationIDs.makeIterator()
        let observations = try MiScaleFrame.observations(
            weight: value, unit: unit, impedanceOhms: impedanceOhms, sessionID: sessionID, source: source,
            makeID: { ids.next() ?? UUID() })
        return (Session(id: sessionID, time: time, state: .confirmed), observations)
    }
}

enum ScaleResult {
    case measured(ScaleMeasurement)
    case failed(SessionFailure)
}

enum ScaleWeighIn {
    static func run(timeout: Duration = .seconds(60), progress: @escaping @Sendable (SessionProgress) -> Void) async -> ScaleResult {
        switch await session().run(timeout: timeout, progress: progress) {
        case .candidate(let candidate): .measured(ScaleMeasurement(candidate))
        case .failed(let failure): .failed(failure)
        }
    }
}

private func session() -> MeasurementSession {
    #if DEBUG
    if FakeScaleScanner.isRequested {
        return MeasurementSession(scanner: FakeScaleScanner(), settleWindow: .seconds(1), impedanceWindow: .seconds(3))
    }
    #endif
    return MeasurementSession(scanner: CoreBluetoothScanner())
}

extension SessionFailure {
    var message: LocalizedStringResource? {
        switch self {
        case .permissionDenied: "Bluetooth is off for SomaFuse. Allow it in Settings, or enter your weight manually."
        case .bluetoothOff: "Bluetooth is turned off. Turn it on, or enter your weight manually."
        case .unsupported: "This device cannot use Bluetooth. Enter your weight manually."
        case .timedOut: "No reading arrived. Try again, or enter your weight manually."
        case .cancelled: nil
        }
    }
}
