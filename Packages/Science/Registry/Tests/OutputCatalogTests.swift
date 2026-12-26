import Testing
import SomaFuseCore
@testable import SomaFuseScience

@Suite struct OutputCatalogTests {
    private let catalog = OutputCatalog.v1
    private let registry = EquationRegistry.v1

    @Test func listsThirteenUniqueOutputsAtVersionTwo() {
        #expect(catalog.version == "2")
        #expect(catalog.outputs.count == 13)
        #expect(Set(catalog.outputs.map(\.id)) == Set(CatalogOutputID.allCases))
    }

    @Test func everyUnavailableOutputHasReasons() {
        for output in catalog.outputs {
            if case .unavailable(let reasons) = catalog.status(for: output.id, registry: registry) {
                #expect(!reasons.isEmpty, "\(output.id)")
            }
        }
    }

    @Test func muscleMassNeverLinksToFatFreeMass() {
        let muscle = catalog.output(.muscleMass)
        #expect(muscle?.metric == .muscleMass)
        #expect(catalog.outputs.allSatisfy { $0.metric != .fatFreeMass })
        #expect(catalog.status(for: .muscleMass, registry: registry) == .unavailable([.vendorDefinitionOnly, .requiresIndependentValidation]))
    }

    @Test func stockOutputsMapToRegisteredStockModels() throws {
        for output in catalog.outputs where !output.isDirectMeasurement && output.id != .bodyMassIndex {
            let model = try #require(output.models.first, "\(output.id)")
            let entry = try #require(registry.entry(for: model), "\(output.id)")
            #expect(entry.evidence == .stockCompatible, "\(output.id)")
            #expect(entry.metric == output.metric, "\(output.id)")
        }
    }

    @Test func bodyMassIndexUsesVerifiedModelAndWeightIsMeasured() throws {
        #expect(catalog.status(for: .weight, registry: registry) == .measured)
        #expect(catalog.status(for: .bodyMassIndex, registry: registry) == .estimated(EquationRegistry.bodyMassIndex))
        let empty = try EquationRegistry(entries: [])
        #expect(catalog.status(for: .bodyMassIndex, registry: empty) == .unavailable([.noCompatibleEquation]))
    }
}
