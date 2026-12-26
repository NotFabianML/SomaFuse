import Foundation
import SomaFuseCore

extension EquationRegistry {
    public static let plausibleImpedanceOhms = 200.0...1200.0

    public func consumedObservations(_ entry: EquationEntry, sessionID: UUID, in observations: [Observation]) -> [Observation] {
        let needs = Set(entry.inputs)
        var metrics = Set<Metric>()
        if needs.contains(.weight) || !needs.contains(.impedance) { metrics.insert(.weight) }
        if needs.contains(.impedance) { metrics.insert(.impedanceMagnitude) }
        return observations.filter { metrics.contains($0.metric) && $0.sessionID == sessionID }
    }

    public static func impedanceReading(in observations: [Observation]) -> Observation? {
        observations
            .filter { $0.metric == .impedanceMagnitude }
            .max { ($0.source.acquiredAt, $0.id.uuidString) < ($1.source.acquiredAt, $1.id.uuidString) }
    }

    func evaluateComposition(_ entry: EquationEntry, sessionID: UUID, snapshot: InputSnapshot) throws -> EquationEvaluation {
        let needs = Set(entry.inputs)
        let lineage = consumedObservations(entry, sessionID: sessionID, in: snapshot.observations)
        if let blocked = try sessionGate(entry, sessionID: sessionID, snapshot: snapshot, lineage: lineage) { return blocked }

        var restrictions = Set<Restriction>()
        var flags = Set<QualityFlag>()
        let weight = needs.contains(.weight)
            ? resolveWeight(lineage.filter { $0.metric == .weight }, restrictions: &restrictions, flags: &flags)?.1.value
            : nil

        let profile = snapshot.profile?.inputs
        if !needs.isDisjoint(with: [.height, .age, .sex]), profile == nil { restrictions.insert(.missingProfile) }
        var height: Double?
        if needs.contains(.height), let profile {
            if let centimeters = profile.heightCentimeters, centimeters.isFinite, centimeters > 0 {
                height = centimeters
            } else {
                restrictions.insert(.invalidHeight)
                flags.insert(.heightNotSet)
            }
        }
        var age: Double?
        if needs.contains(.age), let profile {
            let date = lineage.map(\.source.acquiredAt).max()
            age = date.flatMap(profile.ageYears(at:)).map(Double.init)
            if profile.birthDate == nil {
                restrictions.insert(.missingProfile)
                flags.insert(.ageNotSet)
            } else if age == nil {
                restrictions.insert(.missingMeasurement)
            }
        }
        var sex: BiologicalSex?
        if needs.contains(.sex), let profile {
            sex = profile.sex
            if sex == nil {
                restrictions.insert(.missingProfile)
                flags.insert(.sexNotSet)
            }
        }
        var ohms: Double?
        if needs.contains(.impedance) {
            let (missing, missingFlags) = impedanceRestrictions(entry, lineage: lineage, snapshot: snapshot)
            restrictions.formUnion(missing)
            flags.formUnion(missingFlags)
            if case .scalar(let value)? = Self.impedanceReading(in: lineage)?.value {
                ohms = value.value
                if !Self.plausibleImpedanceOhms.contains(value.value) {
                    restrictions.insert(.implausibleImpedance)
                    flags.insert(.impedanceOutsidePlausibleRange)
                }
            }
        }

        guard restrictions.isEmpty else {
            return try makeEvaluation(entry, sessionID: sessionID, snapshot: snapshot, lineage: lineage, restrictions: restrictions, flags: flags)
        }
        let outcome = try compositionOutcome(entry.calculation, weight: weight, height: height, age: age, sex: sex, ohms: ohms)
        return EquationEvaluation(
            model: entry.model,
            citations: entry.citations,
            outcome: outcome,
            estimate: try estimate(entry, sessionID: sessionID, snapshot: snapshot, lineage: lineage, outcome: outcome, assumptions: assumptions(for: entry, flags: flags)),
            bodyMassIndexInputs: nil,
            qualityFlags: try Set(flags.map(Self.flag)),
            assumptions: assumptions(for: entry, flags: flags)
        )
    }

    private func compositionOutcome(
        _ calculation: Calculation,
        weight: Double?,
        height: Double?,
        age: Double?,
        sex: BiologicalSex?,
        ohms: Double?
    ) throws -> EstimateOutcome {
        let isMale = sex.map { $0 == .male }
        switch calculation {
        case .wu2015FatFreeMass, .wu2015FatMass, .wu2015FatPercentage, .wu2015FatFreeMassIndex, .wu2015FatMassIndex, .cunningham1980RestingEnergy:
            let outcome = try WuFatFreeMass.evaluate(
                WuFatFreeMassInputs(weightKilograms: weight, heightCentimeters: height, ageYears: age, sex: sex, impedanceOhms: ohms)
            )
            guard case .available(let fatFree) = outcome, let weight, let height else { return outcome }
            let fatMass = weight - fatFree.value.value
            let squaredMeters = height * height / 10_000
            switch calculation {
            case .wu2015FatMass: return try quantity(fatMass, .kilogram)
            case .wu2015FatPercentage: return try quantity(fatMass / weight * 100, .percent)
            case .wu2015FatFreeMassIndex: return try quantity(fatFree.value.value / squaredMeters, .kilogramPerSquareMeter)
            case .wu2015FatMassIndex: return try quantity(fatMass / squaredMeters, .kilogramPerSquareMeter)
            case .cunningham1980RestingEnergy: return try quantity(500 + 22 * fatFree.value.value, .kilocaloriePerDay)
            default: return outcome
            }
        case .matias2021FatFreeMass:
            do throws(MatiasFatFreeMass.ValidationError) {
                return .available(try MatiasFatFreeMass.evaluate(
                    MatiasFatFreeMassInputs(heightCentimeters: height, ageYears: age, isMale: isMale, resistanceOhms: ohms, weightKilograms: weight)
                ))
            } catch {
                return try refusal(age: error == .ageOutOfRange, height: error == .invalidHeight)
            }
        case .watson1980TotalBodyWater, .watson1980BodyWaterPercentage:
            let water: Quantity
            do throws(WatsonTotalBodyWater.ValidationError) {
                water = try WatsonTotalBodyWater.evaluate(
                    WatsonTotalBodyWaterInputs(weightKilograms: weight, heightCentimeters: height, ageYears: age, isMale: isMale)
                )
            } catch {
                return try refusal(age: error == .ageOutOfRange, height: error == .invalidHeight)
            }
            guard let weight, calculation == .watson1980BodyWaterPercentage else { return .available(water) }
            return try quantity(water.value.value / weight * 100, .percent)
        case .janssen2000SkeletalMuscle:
            do throws(JanssenSkeletalMuscle.ValidationError) {
                return .available(try JanssenSkeletalMuscle.evaluate(
                    JanssenSkeletalMuscleInputs(heightCentimeters: height, ageYears: age, isMale: isMale, resistanceOhms: ohms)
                ))
            } catch {
                return try refusal(age: error == .ageOutOfRange, height: error == .invalidHeight)
            }
        case .mifflinStJeor1990RestingEnergy:
            let energy: MifflinStJeorRestingEnergyResult
            do throws(MifflinStJeorRestingEnergy.ValidationError) {
                energy = try MifflinStJeorRestingEnergy.evaluate(
                    MifflinStJeorRestingEnergyInputs(weightKilograms: weight, heightCentimeters: height, ageYears: age, isMale: isMale)
                )
            } catch {
                return try refusal(age: error == .ageOutOfRange, height: error == .invalidHeight)
            }
            return try quantity(energy.kilocaloriesPerDay, .kilocaloriePerDay)
        case .bodyMassIndex22ReferenceWeight:
            do throws(BMIReferenceWeight.ValidationError) {
                return .available(try BMIReferenceWeight.evaluate(BMIReferenceWeightInputs(heightCentimeters: height)))
            } catch {
                return try refusal(age: false, height: error == .invalidHeight)
            }
        case .miFitStockFatPercentage, .miFitStockWaterPercentage, .miFitStockBoneMass, .miFitStockMuscleMass, .miFitStockProteinPercentage, .miFitStockVisceralFat, .miFitStockBasalMetabolism, .miFitStockMetabolicAge, .miFitStockIdealWeight, .miFitStockLeanBodyMass, .miFitStockBodyType, .miFitStockBodyScore:
            return try miFitStockOutcome(calculation, weight: weight, height: height, age: age, isMale: isMale, ohms: ohms)
        case .bodyMassIndex, .notImplemented:
            return try refusal(age: false, height: false)
        }
    }

    func quantity(_ value: Double, _ unit: MeasurementUnit) throws -> EstimateOutcome {
        guard value.isFinite, value >= 0 else {
            return try refused(value.isFinite ? .negativeResult : .nonFiniteResult, restriction: .unsupportedModel)
        }
        return .available(Quantity(value: try Scalar(value), unit: unit))
    }

    private func refusal(age: Bool, height: Bool) throws -> EstimateOutcome {
        if age { return try refused(.ageOutOfRange, restriction: .unsupportedModel) }
        if height { return try refused(.heightNotSet, restriction: .invalidHeight) }
        return try refused(.nonFiniteResult, restriction: .unsupportedModel)
    }

    func refused(_ flag: QualityFlag, restriction: Restriction) throws -> EstimateOutcome {
        .unavailable(try UnavailableReason(restrictions: [restriction], qualityFlags: [Self.flag(flag)]))
    }
}
