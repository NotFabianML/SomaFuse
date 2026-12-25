import Foundation
import SomaFuseCore
import SomaFuseStorage

struct Reading: Identifiable, Hashable {
    let id: UUID
    let capturedAt: Date
    let weight: Measurement<UnitMass>
    let origin: Origin

    init?(_ stored: StoredSession) {
        guard let weight = stored.observations.first(where: { $0.metric == .weight }),
              case .scalar(let input) = weight.input,
              let unit = weight.inputUnit.mass
        else { return nil }
        id = stored.session.id
        capturedAt = stored.session.time.instant
        self.weight = Measurement(value: input.value, unit: unit)
        origin = weight.origin
    }
}
