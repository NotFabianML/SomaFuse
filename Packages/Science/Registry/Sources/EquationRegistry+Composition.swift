import Foundation
import SomaFuseCore

extension EquationRegistry {
    public static let plausibleImpedanceOhms = 200.0...1200.0

    func evaluateComposition(_ entry: EquationEntry, sessionID: UUID, snapshot: InputSnapshot) throws -> EquationEvaluation {
        let needs = Set(entry.inputs)
        var metrics = Set<Metric>()
        if needs.contains(.weight) || !needs.contains(.impedance) { metrics.insert(.weight) }
        if needs.contains(.impedance) { metrics.insert(.impedanceMagnitude) }
        let lineage = snapshot.observations.filter { metrics.contains($0.metric) && $0.sessionID == sessionID }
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
            let magnitude = lineage.filter { $0.metric == .impedanceMagnitude }.sorted { $0.id.uuidString < $1.id.uuidString }
            if case .scalar(let value)? = magnitude.first?.value {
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
            estimate: try estimate(entry, sessionID: sessionID, snapshot: snapshot, lineage: lineage, outcome: outcome),
            bodyMassIndexInputs: nil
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
        case .wu2015FatFreeMass, .wu2015FatMass, .wu2015FatPercentage:
            let outcome = try WuFatFreeMass.evaluate(
                WuFatFreeMassInputs(weightKilograms: weight, heightCentimeters: height, ageYears: age, sex: sex, impedanceOhms: ohms)
            )
            guard case .available(let fatFree) = outcome, let weight else { return outcome }
            let fatMass = weight - fatFree.value.value
            switch calculation {
            case .wu2015FatMass: return try quantity(fatMass, .kilogram)
            case .wu2015FatPercentage: return try quantity(fatMass / weight * 100, .percent)
            default: return outcome
            }
        case .watson1980TotalBodyWater, .watson1980BodyWaterPercentage:
            guard let water = try? WatsonTotalBodyWater.evaluate(
                WatsonTotalBodyWaterInputs(weightKilograms: weight, heightCentimeters: height, ageYears: age, isMale: isMale)
            ), let weight else { return try outOfRange() }
            return calculation == .watson1980TotalBodyWater ? .available(water) : try quantity(water.value.value / weight * 100, .percent)
        case .janssen2000SkeletalMuscle:
            guard let muscle = try? JanssenSkeletalMuscle.evaluate(
                JanssenSkeletalMuscleInputs(heightCentimeters: height, ageYears: age, isMale: isMale, resistanceOhms: ohms)
            ) else { return try outOfRange() }
            return .available(muscle)
        case .mifflinStJeor1990RestingEnergy:
            guard let energy = try? MifflinStJeorRestingEnergy.evaluate(
                MifflinStJeorRestingEnergyInputs(weightKilograms: weight, heightCentimeters: height, ageYears: age, isMale: isMale)
            ) else { return try outOfRange() }
            return try quantity(energy.kilocaloriesPerDay, .kilocaloriePerDay)
        case .bodyMassIndex22ReferenceWeight:
            guard let reference = try? BMIReferenceWeight.evaluate(BMIReferenceWeightInputs(heightCentimeters: height)) else {
                return try outOfRange()
            }
            return .available(reference)
        case .bodyMassIndex, .notImplemented:
            return try outOfRange()
        }
    }

    private func quantity(_ value: Double, _ unit: MeasurementUnit) throws -> EstimateOutcome {
        guard value.isFinite, value >= 0 else {
            return .unavailable(try UnavailableReason(restrictions: [.unsupportedModel], qualityFlags: [Self.flag(.nonFiniteResult)]))
        }
        return .available(Quantity(value: try Scalar(value), unit: unit))
    }

    private func outOfRange() throws -> EstimateOutcome {
        .unavailable(try UnavailableReason(restrictions: [.unsupportedModel], qualityFlags: [Self.flag(.ageOutOfRange)]))
    }
}
