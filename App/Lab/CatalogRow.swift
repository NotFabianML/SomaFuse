import Foundation
import SomaFuseScience

struct CatalogRow: Identifiable, Hashable {
    let id: CatalogOutputID
    let status: CatalogStatus

    static func rows(catalog: OutputCatalog = .v1, registry: EquationRegistry = .v1) -> [CatalogRow] {
        catalog.outputs.compactMap { output in
            catalog.status(for: output.id, registry: registry).map { CatalogRow(id: output.id, status: $0) }
        }
    }
}

extension CatalogOutputID {
    var label: LocalizedStringResource {
        switch self {
        case .weight: "Weight"
        case .bodyMassIndex: "BMI"
        case .bodyFatPercentage: "Body fat"
        case .muscleMass: "Muscle mass"
        case .bodyWater: "Body water"
        case .proteinPercentage: "Protein"
        case .visceralFat: "Visceral fat"
        case .basalMetabolism: "Basal metabolism"
        case .boneMass: "Bone mass"
        case .bodyAge: "Body age"
        case .idealWeight: "Ideal weight"
        case .bodyType: "Body type"
        case .healthScore: "Health score"
        }
    }
}

extension CatalogReason {
    var explanation: LocalizedStringResource {
        switch self {
        case .noCompatibleEquation: "No compatible published equation for this scale."
        case .vendorDefinitionOnly: "Only the vendor's own definition is available."
        case .requiresIndependentValidation: "Needs independent validation first."
        case .requiresResistanceAndReactance: "Needs resistance and reactance, which this scale does not report."
        case .notACompositionMeasure: "A vendor comparison, not a body composition measure."
        }
    }
}
