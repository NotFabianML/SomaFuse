import Foundation
import SomaFuseCore

struct ManualWeightEntry: Hashable, Sendable {
    let value: Double
    let unit: MeasurementUnit

    func confirmedReading(at instant: Date, in timeZone: TimeZone) throws -> (session: Session, observation: Observation) {
        let sessionID = UUID()
        let time = try CaptureTime(instant: instant, utcOffsetSeconds: timeZone.secondsFromGMT(for: instant))
        let source = Source(
            provider: try Identifier("manual"),
            key: try Identifier("this-iphone"),
            acquiredAt: instant,
            sampleID: nil
        )
        let observation = try Observation(
            id: UUID(),
            sessionID: sessionID,
            metric: .weight,
            origin: .manual,
            input: .scalar(try Scalar(value)),
            inputUnit: unit,
            source: source
        )
        return (Session(id: sessionID, time: time, state: .confirmed), observation)
    }
}

extension DecimalInputError {
    var weightMessage: LocalizedStringResource {
        switch self {
        case .empty: "Enter a weight."
        case .invalid: "Enter a valid number."
        case .notPositive: "Weight must be greater than zero."
        }
    }
}
