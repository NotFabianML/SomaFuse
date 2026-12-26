import Foundation
import SomaFuseCore

extension MiScaleFrame {
    public func observations(
        sessionID: UUID,
        source: Source,
        makeID: () -> UUID = UUID.init
    ) throws -> [Observation] {
        guard isStabilized, !isLoadRemoved else { return [] }
        return try MiScaleFrame.observations(
            weight: weight, unit: unit, impedanceOhms: impedanceOhms,
            sessionID: sessionID, source: source, makeID: makeID)
    }

    public static func observations(
        weight: Double,
        unit: MeasurementUnit,
        impedanceOhms: Double?,
        sessionID: UUID,
        source: Source,
        makeID: () -> UUID = UUID.init
    ) throws -> [Observation] {
        let weightObservation = try Observation(
            id: makeID(), sessionID: sessionID, metric: .weight, origin: .measured,
            input: .scalar(Scalar(weight)), inputUnit: unit, source: source)
        let impedance: ObservationValue = try impedanceOhms.map { .scalar(try Scalar($0)) } ?? .missing(.notReported)
        let impedanceObservation = try Observation(
            id: makeID(), sessionID: sessionID, metric: .impedanceMagnitude, origin: .measured,
            input: impedance, inputUnit: .ohm, source: source)
        return [weightObservation, impedanceObservation]
    }
}
