import Foundation

public struct MiFitStockInputs: Hashable, Sendable {
    public let weightKilograms: Double
    public let heightCentimeters: Double
    public let ageYears: Double
    public let isMale: Bool
    public let impedanceOhms: Double

    public init(weightKilograms: Double, heightCentimeters: Double, ageYears: Double, isMale: Bool, impedanceOhms: Double) {
        self.weightKilograms = weightKilograms
        self.heightCentimeters = heightCentimeters
        self.ageYears = ageYears
        self.isMale = isMale
        self.impedanceOhms = impedanceOhms
    }
}

public struct MiFitStockFormulas: Sendable {
    public static let maximumHeightCentimeters = 220.0
    public static let weightRangeKilograms = 10.0...200.0
    public static let maximumAgeYears = 99.0

    private let weight: Double
    private let height: Double
    private let age: Double
    private let isMale: Bool
    private let impedance: Double

    public init(_ inputs: MiFitStockInputs) {
        weight = inputs.weightKilograms
        height = inputs.heightCentimeters
        age = inputs.ageYears
        isMale = inputs.isMale
        impedance = inputs.impedanceOhms
    }

    public static func isWithinStockLimits(weightKilograms: Double?, heightCentimeters: Double?, ageYears: Double?) -> Bool {
        (heightCentimeters.map { $0 <= maximumHeightCentimeters } ?? true)
            && (weightKilograms.map { weightRangeKilograms.contains($0) } ?? true)
            && (ageYears.map { $0 <= maximumAgeYears } ?? true)
    }

    private func clamp(_ value: Double, _ low: Double, _ high: Double) -> Double {
        min(max(value, low), high)
    }

    public var leanBodyMassCoefficient: Double {
        var lean = height * 9.058 / 100 * (height / 100)
        lean += weight * 0.32 + 12.226
        lean -= impedance * 0.0068
        lean -= age * 0.0542
        return lean
    }

    public var basalMetabolism: Double {
        var bmr = isMale
            ? 877.8 + weight * 14.916 - height * 0.726 - age * 8.976
            : 864.6 + weight * 10.2036 - height * 0.39336 - age * 6.204
        if bmr > (isMale ? 2322 : 2996) { bmr = 5000 }
        return clamp(bmr, 500, 10000)
    }

    public var fatPercentage: Double {
        let constant = isMale ? 0.8 : (age <= 49 ? 9.25 : 7.25)
        var coefficient = 1.0
        if isMale && weight < 61 {
            coefficient = 0.98
        } else if !isMale && weight > 60 {
            coefficient = height > 160 ? 0.96 * 1.03 : 0.96
        } else if !isMale && weight < 50 {
            coefficient = height > 160 ? 1.02 * 1.03 : 1.02
        }
        var fat = (1.0 - (leanBodyMassCoefficient - constant) * coefficient / weight) * 100
        if fat > 63 { fat = 75 }
        return clamp(fat, 5, 75)
    }

    public var waterPercentage: Double {
        var water = (100 - fatPercentage) * 0.7
        let coefficient = water <= 50 ? 1.02 : 0.98
        if water * coefficient >= 65 { water = 75 }
        return clamp(water * coefficient, 35, 75)
    }

    public var boneMass: Double {
        let base = isMale ? 0.18016894 : 0.245691014
        var bone = (base - leanBodyMassCoefficient * 0.05158) * -1
        bone += bone > 2.2 ? 0.1 : -0.1
        if bone > (isMale ? 5.2 : 5.1) { bone = 8 }
        return clamp(bone, 0.5, 8)
    }

    public var muscleMass: Double {
        var muscle = weight - fatPercentage * 0.01 * weight - boneMass
        if muscle >= (isMale ? 93.5 : 84) { muscle = 120 }
        return clamp(muscle, 10, 120)
    }

    public var visceralFat: Double {
        let level: Double
        if isMale {
            if height < weight * 1.6 {
                let sub = (height * 0.4 - height * (height * 0.0826)) * -1
                level = weight * 305 / (sub + 48) - 2.9 + age * 0.15
            } else {
                let sub = 0.765 + height * -0.0015
                level = (height * 0.143 - weight * sub) * -1 + age * 0.15 - 5.0
            }
        } else if weight > (13 - height * 0.5) * -1 {
            let sub = height * 1.45 + height * 0.1158 * height - 120
            level = weight * 500 / sub - 6 + age * 0.07
        } else {
            let sub = 0.691 + height * -0.0024 + height * -0.0024
            level = (height * 0.027 - sub * weight) * -1 + age * 0.07 - age
        }
        return clamp(level, 1, 50)
    }

    public var bodyMassIndex: Double {
        clamp(weight / (height / 100 * (height / 100)), 10, 90)
    }

    public var idealWeight: Double {
        isMale ? (height - 80) * 0.7 : (height - 70) * 0.6
    }

    public var proteinPercentage: Double {
        clamp(muscleMass / weight * 100 - waterPercentage, 5, 32)
    }

    public var metabolicAge: Double {
        let years = isMale
            ? height * -0.7471 + weight * 0.9161 + age * 0.4184 + impedance * 0.0517 + 54.2267
            : height * -1.1165 + weight * 1.5784 + age * 0.4615 + impedance * 0.0415 + 83.2548
        return clamp(years, 15, 80)
    }

    var fatScale: [Double] {
        let female: [(Double, [Double])] = [
            (12, [12, 21, 30, 34]), (14, [15, 24, 33, 37]), (16, [18, 27, 36, 40]), (18, [20, 28, 37, 41]),
            (40, [21, 28, 35, 40]), (60, [22, 29, 36, 41]), (100, [23, 30, 37, 42])
        ]
        let male: [(Double, [Double])] = [
            (18, [7, 16, 25, 30]), (40, [11, 17, 22, 27]), (60, [12, 18, 23, 28]), (100, [14, 20, 25, 30])
        ]
        return (isMale ? male : female).first { age < $0.0 }?.1 ?? []
    }

    var muscleScale: [Double] {
        let tiers: [(Double, Double, [Double], [Double])] = [
            (170, 160, [49.4, 59.5], [36.5, 42.6]),
            (160, 150, [44.0, 52.5], [32.9, 37.6]),
            (0, 0, [38.5, 46.6], [29.1, 34.8])
        ]
        return tiers.first { height >= (isMale ? $0.0 : $0.1) }.map { isMale ? $0.2 : $0.3 } ?? []
    }

    var boneScale: [Double] {
        let tiers: [(Double, Double, [Double], [Double])] = [
            (75, 60, [2.0, 4.2], [1.8, 3.9]),
            (60, 45, [1.9, 4.1], [1.5, 3.8]),
            (0, 0, [1.6, 3.9], [1.3, 3.6])
        ]
        return tiers.first { weight >= (isMale ? $0.0 : $0.1) }.map { isMale ? $0.2 : $0.3 } ?? []
    }

    var waterScaleLow: Double { isMale ? 55.0 : 45.0 }

    var normalBasalMetabolism: Double {
        let coefficient: Double
        switch (isMale, age) {
        case (true, ..<30): coefficient = 21.6
        case (true, ..<50): coefficient = 20.07
        case (true, _): coefficient = 19.35
        case (false, ..<30): coefficient = 21.24
        case (false, ..<50): coefficient = 19.53
        case (false, _): coefficient = 18.63
        }
        return weight * coefficient
    }

    public var bodyType: Double {
        let fat = fatPercentage
        let scale = fatScale
        let factor: Double = fat > scale[2] ? 0 : (fat < scale[1] ? 2 : 1)
        let muscle = muscleMass
        let muscleLimits = muscleScale
        if muscle > muscleLimits[1] { return 2 + factor * 3 }
        if muscle < muscleLimits[0] { return factor * 3 }
        return 1 + factor * 3
    }

    private static func malus(_ data: Double, _ minData: Double, _ maxData: Double, _ maxMalus: Double, _ minMalus: Double) -> Double {
        max((data - maxData) / (minData - maxData) * (maxMalus - minMalus), 0)
    }

    public var bodyScore: Double {
        let fat = fatPercentage
        let bmi = bodyMassIndex
        let protein = proteinPercentage
        return 100
            - bmiDeduction(bmi: bmi, fat: fat)
            - fatDeduction(fat)
            - muscleDeduction(muscleMass)
            - waterDeduction(waterPercentage)
            - visceralDeduction(visceralFat)
            - boneDeduction(boneMass)
            - basalMetabolismDeduction(basalMetabolism)
            - proteinDeduction(protein)
    }

    private func bmiDeduction(bmi: Double, fat: Double) -> Double {
        guard height >= 90 else { return 0 }
        let highFat = fat >= fatScale[2]
        let adult = age >= 18
        if bmi >= 18.5 && adult && !highFat { return 0 }
        if bmi >= 14 && !adult && !highFat { return 0 }
        if bmi <= 14 { return 30 }
        if bmi < 15 { return Self.malus(bmi, 14, 15, 30, 15) + 15 }
        if bmi < 18.5 && adult { return Self.malus(bmi, 15, 18.5, 15, 5) + 5 }
        if bmi >= 32 { return 10 }
        if bmi > 28 { return Self.malus(bmi, 28, 25, 5, 10) + 5 }
        return 0
    }

    private func fatDeduction(_ fat: Double) -> Double {
        let scale = fatScale
        let best = scale[2] - (isMale ? 3.0 : 2.0)
        if fat >= scale[0] && fat < best { return 0 }
        if fat >= scale[3] { return 20 }
        return Self.malus(fat, scale[3], scale[2], 20, 10) + 10
    }

    private func muscleDeduction(_ muscle: Double) -> Double {
        let low = muscleScale[0]
        if muscle >= low { return 0 }
        if muscle < low - 5 { return 10 }
        return Self.malus(muscle, low - 5, low, 10, 5) + 5
    }

    private func waterDeduction(_ water: Double) -> Double {
        let low = waterScaleLow
        if water >= low { return 0 }
        if water <= low - 5 { return 10 }
        return Self.malus(water, low - 5, low, 10, 5) + 5
    }

    private func visceralDeduction(_ level: Double) -> Double {
        if level < 10 { return 0 }
        if level >= 15 { return 15 }
        return Self.malus(level, 15, 10, 15, 10) + 10
    }

    private func boneDeduction(_ bone: Double) -> Double {
        let low = boneScale[0]
        if bone >= low { return 0 }
        if bone <= low - 0.3 { return 10 }
        return Self.malus(bone, low - 0.3, low, 10, 5) + 5
    }

    private func basalMetabolismDeduction(_ bmr: Double) -> Double {
        let normal = normalBasalMetabolism
        if bmr >= normal { return 0 }
        if bmr <= normal - 300 { return 6 }
        return Self.malus(bmr, normal - 300, normal, 6, 3) + 5
    }

    private func proteinDeduction(_ protein: Double) -> Double {
        if protein > 17 { return 0 }
        if protein < 10 { return 10 }
        if protein <= 16 { return Self.malus(protein, 10, 16, 10, 5) + 5 }
        return Self.malus(protein, 16, 17, 5, 3) + 3
    }
}
