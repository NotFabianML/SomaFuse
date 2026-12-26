import Foundation
import SomaFuseCore

extension EquationRegistry {
    public static let miFitStockFatPercentage = model("mi-fit-stock-fat-percentage", "1")
    public static let miFitStockWaterPercentage = model("mi-fit-stock-water-percentage", "1")
    public static let miFitStockBoneMass = model("mi-fit-stock-bone-mass", "1")
    public static let miFitStockMuscleMass = model("mi-fit-stock-muscle-mass", "1")
    public static let miFitStockProteinPercentage = model("mi-fit-stock-protein-percentage", "1")
    public static let miFitStockVisceralFat = model("mi-fit-stock-visceral-fat", "1")
    public static let miFitStockBasalMetabolism = model("mi-fit-stock-basal-metabolism", "1")
    public static let miFitStockMetabolicAge = model("mi-fit-stock-metabolic-age", "1")
    public static let miFitStockIdealWeight = model("mi-fit-stock-ideal-weight", "1")
    public static let miFitStockLeanBodyMass = model("mi-fit-stock-lean-body-mass", "1")
    public static let miFitStockBodyType = model("mi-fit-stock-body-type", "1")
    public static let miFitStockBodyScore = model("mi-fit-stock-body-score", "1")

    static let stockEntries: [EquationEntry] = {
        let citation = Citation(
            title: "lolouk44/xiaomi_mi_scale · community reverse-engineered Mi Fit / Zepp body metrics",
            url: link("https://github.com/lolouk44/xiaomi_mi_scale")
        )
        let magnitudeOnly = SignalRequirement(components: [.magnitude])
        let rows: [(ModelIdentity, Metric, Calculation, SignalRequirement)] = [
            (miFitStockFatPercentage, .bodyFatPercentage, .miFitStockFatPercentage, magnitudeOnly),
            (miFitStockWaterPercentage, .bodyWaterPercentage, .miFitStockWaterPercentage, magnitudeOnly),
            (miFitStockBoneMass, .boneMass, .miFitStockBoneMass, magnitudeOnly),
            (miFitStockMuscleMass, .muscleMass, .miFitStockMuscleMass, magnitudeOnly),
            (miFitStockProteinPercentage, .proteinPercentage, .miFitStockProteinPercentage, magnitudeOnly),
            (miFitStockVisceralFat, .visceralFatLevel, .miFitStockVisceralFat, magnitudeOnly),
            (miFitStockBasalMetabolism, .restingEnergy, .miFitStockBasalMetabolism, .none),
            (miFitStockMetabolicAge, .metabolicAge, .miFitStockMetabolicAge, magnitudeOnly),
            (miFitStockIdealWeight, .referenceWeight, .miFitStockIdealWeight, .none),
            (miFitStockLeanBodyMass, .leanBodyMass, .miFitStockLeanBodyMass, magnitudeOnly),
            (miFitStockBodyType, .bodyType, .miFitStockBodyType, magnitudeOnly),
            (miFitStockBodyScore, .bodyScore, .miFitStockBodyScore, magnitudeOnly)
        ]
        return rows.map { model, metric, calculation, requirement in
            EquationEntry(
                model: model,
                metric: metric,
                evidence: .stockCompatible,
                calculation: calculation,
                requirement: requirement,
                population: "Not published (vendor formula)",
                citations: [citation],
                assumptions: ["Reproduces the formula used by the stock Mi Fit / Zepp app (community reverse-engineered). Not independently validated."]
            )
        }
    }()

    func miFitStockOutcome(
        _ calculation: Calculation,
        weight: Double?,
        height: Double?,
        age: Double?,
        isMale: Bool?,
        ohms: Double?
    ) throws -> EstimateOutcome {
        let needs = Set(calculation.inputs)
        guard let height = height ?? (needs.contains(.height) ? nil : 0) else { return try refused(.heightNotSet, restriction: .invalidHeight) }
        guard let age = age ?? (needs.contains(.age) ? nil : 0) else { return try refused(.ageNotSet, restriction: .missingProfile) }
        guard let isMale = isMale ?? (needs.contains(.sex) ? nil : false) else { return try refused(.sexNotSet, restriction: .missingProfile) }
        guard MiFitStockFormulas.isWithinStockLimits(weightKilograms: weight, heightCentimeters: height, ageYears: age) else {
            return try refused(.inputOutsideStockRange, restriction: .unsupportedModel)
        }
        let formulas = MiFitStockFormulas(MiFitStockInputs(
            weightKilograms: weight ?? 0, heightCentimeters: height, ageYears: age, isMale: isMale, impedanceOhms: ohms ?? 0
        ))
        switch calculation {
        case .miFitStockFatPercentage: return try quantity(formulas.fatPercentage, .percent)
        case .miFitStockWaterPercentage: return try quantity(formulas.waterPercentage, .percent)
        case .miFitStockBoneMass: return try quantity(formulas.boneMass, .kilogram)
        case .miFitStockMuscleMass: return try quantity(formulas.muscleMass, .kilogram)
        case .miFitStockProteinPercentage: return try quantity(formulas.proteinPercentage, .percent)
        case .miFitStockVisceralFat: return try quantity(formulas.visceralFat, .level)
        case .miFitStockBasalMetabolism: return try quantity(formulas.basalMetabolism, .kilocaloriePerDay)
        case .miFitStockMetabolicAge: return try quantity(formulas.metabolicAge, .year)
        case .miFitStockIdealWeight: return try quantity(formulas.idealWeight, .kilogram)
        case .miFitStockLeanBodyMass: return try quantity(formulas.leanBodyMassCoefficient, .kilogram)
        case .miFitStockBodyType: return try quantity(formulas.bodyType, .level)
        case .miFitStockBodyScore: return try quantity(formulas.bodyScore, .point)
        default: return try refused(.nonFiniteResult, restriction: .unsupportedModel)
        }
    }
}
