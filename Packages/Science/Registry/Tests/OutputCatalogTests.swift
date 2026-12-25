import Testing
import SomaFuseCore
@testable import SomaFuseScience

@Suite struct OutputCatalogTests {
    private let catalog = OutputCatalog.v1
    private let registry = EquationRegistry.v1

    @Test func listsThirteenUniqueOutputsAtVersionOne() {
        #expect(catalog.version == "1")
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
        #expect(catalog.status(for: .muscleMass, registry: registry) == .unavailable([.vendorDefinitionOnly, .noCompatibleEquation, .requiresIndependentValidation]))
    }

    @Test func bodyMassIndexUsesVerifiedModelAndWeightIsMeasured() throws {
        #expect(catalog.status(for: .weight, registry: registry) == .measured)
        #expect(catalog.status(for: .bodyMassIndex, registry: registry) == .estimated(EquationRegistry.bodyMassIndex))
        let empty = try EquationRegistry(entries: [])
        #expect(catalog.status(for: .bodyMassIndex, registry: empty) == .unavailable([.noCompatibleEquation]))
    }
}
