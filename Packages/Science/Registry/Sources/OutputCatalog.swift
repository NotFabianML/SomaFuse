import SomaFuseCore

public enum CatalogOutputID: String, CaseIterable, Hashable, Sendable {
    case weight
    case bodyMassIndex
    case bodyFatPercentage
    case muscleMass
    case bodyWater
    case proteinPercentage
    case visceralFat
    case basalMetabolism
    case boneMass
    case bodyAge
    case idealWeight
    case bodyType
    case healthScore
}

public enum CatalogReason: String, Hashable, Sendable {
    case noCompatibleEquation
    case vendorDefinitionOnly
    case requiresIndependentValidation
    case requiresResistanceAndReactance
    case notACompositionMeasure
}

public enum CatalogStatus: Hashable, Sendable {
    case measured
    case estimated(ModelIdentity)
    case stockCompatible(ModelIdentity)
    case unavailable([CatalogReason])
}

public struct CatalogOutput: Hashable, Sendable {
    public let id: CatalogOutputID
    public let unit: MeasurementUnit?
    public let metric: Metric?
    public let models: [ModelIdentity]
    public let isDirectMeasurement: Bool
    public let reasons: [CatalogReason]

    public init(
        id: CatalogOutputID,
        unit: MeasurementUnit? = nil,
        metric: Metric? = nil,
        models: [ModelIdentity] = [],
        isDirectMeasurement: Bool = false,
        reasons: [CatalogReason] = []
    ) {
        self.id = id
        self.unit = unit
        self.metric = metric
        self.models = models
        self.isDirectMeasurement = isDirectMeasurement
        self.reasons = reasons
    }
}

public struct OutputCatalog: Sendable {
    public let version: String
    public let outputs: [CatalogOutput]

    public init(version: String, outputs: [CatalogOutput]) {
        self.version = version
        self.outputs = outputs
    }

    public static let v1 = OutputCatalog(version: "2", outputs: [
        CatalogOutput(id: .weight, unit: .kilogram, metric: .weight, isDirectMeasurement: true),
        CatalogOutput(id: .bodyMassIndex, unit: .kilogramPerSquareMeter, metric: .bodyMassIndex, models: [EquationRegistry.bodyMassIndex], reasons: [.noCompatibleEquation]),
        stock(.bodyFatPercentage, .percent, .bodyFatPercentage, EquationRegistry.miFitStockFatPercentage),
        stock(.muscleMass, .kilogram, .muscleMass, EquationRegistry.miFitStockMuscleMass),
        stock(.bodyWater, .percent, .bodyWaterPercentage, EquationRegistry.miFitStockWaterPercentage),
        stock(.proteinPercentage, .percent, .proteinPercentage, EquationRegistry.miFitStockProteinPercentage),
        stock(.visceralFat, .level, .visceralFatLevel, EquationRegistry.miFitStockVisceralFat),
        stock(.basalMetabolism, .kilocaloriePerDay, .restingEnergy, EquationRegistry.miFitStockBasalMetabolism),
        stock(.boneMass, .kilogram, .boneMass, EquationRegistry.miFitStockBoneMass),
        stock(.bodyAge, .year, .metabolicAge, EquationRegistry.miFitStockMetabolicAge),
        stock(.idealWeight, .kilogram, .referenceWeight, EquationRegistry.miFitStockIdealWeight),
        stock(.bodyType, .level, .bodyType, EquationRegistry.miFitStockBodyType),
        stock(.healthScore, .point, .bodyScore, EquationRegistry.miFitStockBodyScore)
    ])

    private static func stock(_ id: CatalogOutputID, _ unit: MeasurementUnit, _ metric: Metric, _ model: ModelIdentity) -> CatalogOutput {
        CatalogOutput(id: id, unit: unit, metric: metric, models: [model], reasons: [.vendorDefinitionOnly, .requiresIndependentValidation])
    }

    public func output(_ id: CatalogOutputID) -> CatalogOutput? {
        outputs.first { $0.id == id }
    }

    public func status(for id: CatalogOutputID, registry: EquationRegistry) -> CatalogStatus? {
        guard let output = output(id) else { return nil }
        if output.isDirectMeasurement { return .measured }
        let verified = output.models.first { registry.entry(for: $0)?.evidence == .verified }
        if let verified { return .estimated(verified) }
        if let stock = output.models.first(where: { registry.entry(for: $0)?.evidence == .stockCompatible }) { return .stockCompatible(stock) }
        return .unavailable(output.reasons.isEmpty ? [.noCompatibleEquation] : output.reasons)
    }
}
