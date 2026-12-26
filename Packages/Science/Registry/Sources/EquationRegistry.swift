import Foundation
import SomaFuseCore

public struct EquationRegistry: Sendable {
    public let entries: [EquationEntry]

    public init(entries: [EquationEntry]) throws {
        var seen = Set<ModelIdentity>()
        for entry in entries where !seen.insert(entry.model).inserted {
            throw CoreError.lineageMismatch
        }
        self.entries = entries
    }

    public static let bodyMassIndex = model("bmi", "1")
    public static let kyle = model("kyle-2001", "unverified")
    public static let matias = model("matias-2021-ffm", "unverified")
    public static let moissl = model("moissl-2006", "unverified")
    public static let chamney = model("chamney-2007", "unverified")
    public static let wu = model("wu-2015-ffm", "unverified")
    public static let wuFatMass = model("wu-2015-fat-mass", "unverified")
    public static let wuFatPercentage = model("wu-2015-fat-percentage", "unverified")
    public static let watson = model("watson-1980-tbw", "unverified")
    public static let watsonPercentage = model("watson-1980-tbw-percentage", "unverified")
    public static let janssen = model("janssen-2000-smm", "unverified")
    public static let mifflin = model("mifflin-st-jeor-1990", "unverified")
    public static let referenceWeight = model("bmi-22-reference-weight", "unverified")
    public static let wuFatFreeMassIndex = model("wu-2015-ffmi", "unverified")
    public static let wuFatMassIndex = model("wu-2015-fmi", "unverified")
    public static let cunningham = model("cunningham-1980-bmr", "unverified")

    public static let v1: EquationRegistry = {
        let cdc = Citation(title: "CDC · About BMI", url: link("https://www.cdc.gov/bmi/about/index.html"))
        let kyle = Citation(title: "Kyle et al. · single prediction equation for BIA in adults", url: link("https://pubmed.ncbi.nlm.nih.gov/11312069/"))
        let matias = Citation(title: "Matias et al. · fat-free mass BIA equation for athletes, Int J Sports Med 2021;42:27-32", url: link("https://doi.org/10.1055/a-1179-6236"))
        let moissl = Citation(title: "Moissl et al. · spectroscopy body composition model", url: link("https://doi.org/10.1088/0967-3334/27/9/012"))
        let chamney = Citation(title: "Chamney et al. · spectroscopy body composition model", url: link("https://doi.org/10.1093/ajcn/85.1.80"))
        let wu = Citation(
            title: "Wu et al. · foot-to-foot BIA fat-free mass in healthy Asian individuals, Nutr J 14:52, Table 3 equation 2",
            url: link("https://doi.org/10.1186/s12937-015-0041-0")
        )
        let watson = Citation(title: "Watson et al. · total body water volumes for adult males and females, Am J Clin Nutr 33:27", url: link("https://doi.org/10.1093/ajcn/33.1.27"))
        let janssen = Citation(title: "Janssen et al. · skeletal muscle mass by bioelectrical impedance, J Appl Physiol 89:465", url: link("https://doi.org/10.1152/jappl.2000.89.2.465"))
        let mifflin = Citation(title: "Mifflin et al. · predictive equation for resting energy expenditure, Am J Clin Nutr 51:241", url: link("https://doi.org/10.1093/ajcn/51.2.241"))
        let vanItallie = Citation(title: "VanItallie et al. · height-normalized indices of the body's fat-free mass and fat mass, Am J Clin Nutr 52(6):953-959", url: link("https://doi.org/10.1093/ajcn/52.6.953"))
        let cunningham = Citation(title: "Cunningham · a reanalysis of the factors influencing basal metabolic rate in normal adults, Am J Clin Nutr 33(11):2372-2374", url: link("https://doi.org/10.1093/ajcn/33.11.2372"))
        let litreAssumption = "1 L of body water counted as 1 kg"
        let wuRequirement = SignalRequirement(
            electrodePath: .footToFoot,
            frequencyHertz: 50_000,
            minimumFrequencyCount: 1,
            components: [.magnitude]
        )
        let spectroscopy = SignalRequirement(
            electrodePath: .handToFoot,
            minimumFrequencyCount: 2,
            components: [.resistance, .reactance]
        )
        let entries = [
            EquationEntry(
                model: bodyMassIndex,
                metric: .bodyMassIndex,
                evidence: .verified,
                calculation: .bodyMassIndex,
                requirement: .none,
                population: "Weight in kg divided by squared height in metres from validated cm. No category, diagnosis or threshold.",
                citations: [cdc]
            ),
            EquationEntry(
                model: Self.kyle,
                metric: .fatFreeMass,
                evidence: .unverified,
                calculation: .notImplemented,
                requirement: SignalRequirement(
                    electrodePath: .handToFoot,
                    frequencyHertz: 50_000,
                    minimumFrequencyCount: 1,
                    components: [.resistance, .reactance]
                ),
                population: "Requires compatible whole-body resistance and reactance. Blocked on the foot-to-foot magnitude signal.",
                citations: [kyle]
            ),
            EquationEntry(
                model: Self.matias,
                metric: .fatFreeMass,
                evidence: .unverified,
                calculation: .matias2021FatFreeMass,
                requirement: wuRequirement,
                population: "Elite athletes, n = 142, age 22.9 ± 5.0 y, 50 kHz phase-sensitive impedance against a four-compartment model. Applied to ages 18-40 y. Not a default for the general population. Research use only.",
                citations: [matias],
                assumptions: [
                    "impedance magnitude used as resistance",
                    "Fitted in athletes, so it may not suit your body type"
                ]
            ),
            EquationEntry(
                model: Self.moissl,
                metric: .fatFreeMass,
                evidence: .unverified,
                calculation: .notImplemented,
                requirement: spectroscopy,
                population: "Candidate for a separate spectroscopy harness. Needs suitable spectra and verified fit residuals.",
                citations: [moissl]
            ),
            EquationEntry(
                model: Self.chamney,
                metric: .fatFreeMass,
                evidence: .unverified,
                calculation: .notImplemented,
                requirement: spectroscopy,
                population: "Candidate for a separate spectroscopy harness. Needs suitable spectra and verified fit residuals.",
                citations: [chamney]
            ),
            EquationEntry(
                model: Self.wu,
                metric: .fatFreeMass,
                evidence: .unverified,
                calculation: .wu2015FatFreeMass,
                requirement: wuRequirement,
                population: "Healthy Asian adults and adolescents, n = 554, age 16-75 y, BMI 15.8-43.1 kg/m2. Foot-to-foot 50 kHz impedance against DXA. Uses height in cm, weight in kg, age in years, sex and impedance in ohm. Research use only.",
                publishedError: "SEE 3.17 kg, r2 0.92",
                citations: [wu]
            ),
            EquationEntry(
                model: Self.wuFatMass,
                metric: .fatMass,
                evidence: .unverified,
                calculation: .wu2015FatMass,
                requirement: wuRequirement,
                population: "Weight minus Wu fat-free mass from the same reading. Inherits the Wu population and error.",
                citations: [wu],
                source: Self.wu
            ),
            EquationEntry(
                model: Self.wuFatPercentage,
                metric: .bodyFatPercentage,
                evidence: .unverified,
                calculation: .wu2015FatPercentage,
                requirement: wuRequirement,
                population: "Fat mass divided by weight times 100, from Wu fat-free mass of the same reading. Inherits the Wu population and error.",
                citations: [wu],
                source: Self.wu
            ),
            EquationEntry(
                model: Self.watson,
                metric: .totalBodyWater,
                evidence: .unverified,
                calculation: .watson1980TotalBodyWater,
                requirement: .none,
                population: "Adults 18 y and older. Litres from weight, height, age and sex, taken as 1 kg per litre. Research use only.",
                citations: [watson],
                assumptions: [litreAssumption]
            ),
            EquationEntry(
                model: Self.watsonPercentage,
                metric: .bodyWaterPercentage,
                evidence: .unverified,
                calculation: .watson1980BodyWaterPercentage,
                requirement: .none,
                population: "Watson total body water divided by weight times 100. Adults 18 y and older.",
                citations: [watson],
                source: Self.watson,
                assumptions: [litreAssumption]
            ),
            EquationEntry(
                model: Self.janssen,
                metric: .skeletalMuscleMass,
                evidence: .unverified,
                calculation: .janssen2000SkeletalMuscle,
                requirement: wuRequirement,
                population: "Adults 18-86 y, whole-body (hand-to-foot) resistance against MRI, while this scale measures foot-to-foot. Skeletal muscle mass, not a vendor muscle value. Research use only.",
                publishedError: "SEE 2.7 kg (9%), r2 0.86",
                citations: [janssen],
                assumptions: [
                    "impedance magnitude used as resistance",
                    "Hand-to-foot equation applied to foot-to-foot impedance; expect a systematic difference."
                ]
            ),
            EquationEntry(
                model: Self.mifflin,
                metric: .restingEnergy,
                evidence: .unverified,
                calculation: .mifflinStJeor1990RestingEnergy,
                requirement: .none,
                population: "Adults 19-78 y. Resting energy expenditure in kcal/day from weight, height, age and sex.",
                citations: [mifflin]
            ),
            EquationEntry(
                model: Self.wuFatFreeMassIndex,
                metric: .fatFreeMassIndex,
                evidence: .unverified,
                calculation: .wu2015FatFreeMassIndex,
                requirement: wuRequirement,
                population: "Wu fat-free mass divided by squared height in metres. Inherits the Wu population and error.",
                citations: [vanItallie, wu],
                source: Self.wu
            ),
            EquationEntry(
                model: Self.wuFatMassIndex,
                metric: .fatMassIndex,
                evidence: .unverified,
                calculation: .wu2015FatMassIndex,
                requirement: wuRequirement,
                population: "Weight minus Wu fat-free mass, divided by squared height in metres. Inherits the Wu population and error.",
                citations: [vanItallie, wu],
                source: Self.wu
            ),
            EquationEntry(
                model: Self.cunningham,
                metric: .restingEnergy,
                evidence: .unverified,
                calculation: .cunningham1980RestingEnergy,
                requirement: wuRequirement,
                population: "Reanalysis of 223 adults from Harris and Benedict's 1919 metabolism studies.",
                citations: [cunningham, wu],
                source: Self.wu,
                assumptions: ["Lean body mass taken from the Wu 2015 fat-free mass estimate."]
            ),
            EquationEntry(
                model: Self.referenceWeight,
                metric: .referenceWeight,
                evidence: .unverified,
                calculation: .bodyMassIndex22ReferenceWeight,
                requirement: .none,
                population: "Weight at BMI 22 kg/m2 for your height. A population convention, not a target.",
                citations: [cdc]
            )
        ] + stockEntries
        guard let registry = try? EquationRegistry(entries: entries) else { preconditionFailure("duplicate registry model") }
        return registry
    }()

    static func model(_ identifier: String, _ version: String) -> ModelIdentity {
        guard let id = try? Identifier(identifier), let ver = try? Identifier(version) else {
            preconditionFailure("blank registry identifier")
        }
        return ModelIdentity(identifier: id, version: ver)
    }

    static func link(_ text: String) -> URL {
        guard let url = URL(string: text) else { preconditionFailure("invalid registry citation") }
        return url
    }

    public func entry(for model: ModelIdentity) -> EquationEntry? {
        entries.first { $0.model == model }
    }

    public func evaluate(_ model: ModelIdentity, sessionID: UUID, snapshot: InputSnapshot) throws -> EquationEvaluation {
        guard let entry = entry(for: model) else {
            return EquationEvaluation(
                model: model,
                citations: [],
                outcome: .unavailable(try UnavailableReason(restrictions: [.unsupportedModel], qualityFlags: [Self.flag(.unregisteredModel)])),
                estimate: nil,
                bodyMassIndexInputs: nil
            )
        }
        return switch entry.calculation {
        case .bodyMassIndex: try evaluateBodyMassIndex(entry, sessionID: sessionID, snapshot: snapshot)
        case .notImplemented: try evaluateImpedance(entry, sessionID: sessionID, snapshot: snapshot)
        default: try evaluateComposition(entry, sessionID: sessionID, snapshot: snapshot)
        }
    }
}

enum QualityFlag: String {
    case unregisteredModel = "unregistered-model"
    case foreignSession = "foreign-session-observation"
    case conflictingWeight = "conflicting-weight-samples"
    case invalidWeight = "invalid-weight-sample"
    case nonFiniteResult = "non-finite-result"
    case negativeResult = "estimate-below-zero"
    case heightNotSet = "height-not-set"
    case capabilitiesMissing = "capabilities-missing"
    case electrodePathUnknown = "electrode-path-unknown"
    case frequenciesUnknown = "frequencies-unknown"
    case componentsUnknown = "impedance-components-unknown"
    case magnitudeOnly = "magnitude-is-not-resistance-or-reactance"
    case duplicateObservation = "duplicate-observation-id"
    case ageNotSet = "age-not-set"
    case sexNotSet = "sex-not-set"
    case ageOutOfRange = "age-outside-published-range"
    case bodyMassIndexOutOfRange = "body-mass-index-outside-published-range"
    case impedanceOutsidePlausibleRange = "impedance-outside-plausible-range"
    case inputOutsideStockRange = "input-outside-stock-app-range"
}

extension EquationRegistry {
    static func flag(_ flag: QualityFlag) throws -> Identifier {
        try Identifier(flag.rawValue)
    }

    func makeEvaluation(
        _ entry: EquationEntry,
        sessionID: UUID,
        snapshot: InputSnapshot,
        lineage: [Observation],
        restrictions: Set<Restriction>,
        flags: Set<QualityFlag>
    ) throws -> EquationEvaluation {
        let reason = try UnavailableReason(restrictions: restrictions, qualityFlags: Set(flags.map(Self.flag)))
        return try EquationEvaluation(
            model: entry.model,
            citations: entry.citations,
            outcome: .unavailable(reason),
            estimate: estimate(entry, sessionID: sessionID, snapshot: snapshot, lineage: lineage, outcome: .unavailable(reason), assumptions: assumptions(for: entry, flags: flags)),
            bodyMassIndexInputs: nil,
            qualityFlags: reason.qualityFlags,
            assumptions: assumptions(for: entry, flags: flags)
        )
    }

    func estimate(
        _ entry: EquationEntry,
        sessionID: UUID,
        snapshot: InputSnapshot,
        lineage: [Observation],
        outcome: EstimateOutcome,
        assumptions: [String]
    ) throws -> Estimate? {
        guard !lineage.isEmpty else { return nil }
        let inputs = try EstimateInputs(
            observationIDs: lineage.map(\.id),
            profileRevision: snapshot.profile?.revision,
            capabilities: snapshot.capabilities
        )
        return try Estimate(sessionID: sessionID, model: entry.model, metric: entry.metric, inputs: inputs, outcome: outcome, assumptions: assumptions)
    }
}
