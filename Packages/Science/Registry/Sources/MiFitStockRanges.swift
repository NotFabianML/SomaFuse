import Foundation
import SomaFuseCore

public enum StockCategory: String, Hashable, Sendable {
    case veryLow
    case low
    case normal
    case high
    case veryHigh
    case severe
    case veryBad
    case bad
    case good
    case better
}

public struct StockRange: Hashable, Sendable {
    public let thresholds: [Double]
    public let categories: [StockCategory]

    public init(thresholds: [Double], categories: [StockCategory]) {
        precondition(categories.count == thresholds.count + 1)
        self.thresholds = thresholds
        self.categories = categories
    }

    public func index(of value: Double) -> Int {
        thresholds.firstIndex { value < $0 } ?? thresholds.count
    }

    public func category(of value: Double) -> StockCategory {
        categories[index(of: value)]
    }

    public static let bodyMassIndex = StockRange(thresholds: [18.5, 25, 28, 32], categories: [.low, .normal, .high, .veryHigh, .severe])
    public static let bodyScore = StockRange(thresholds: [50, 60, 80, 90], categories: [.veryBad, .bad, .normal, .good, .better])
    static let visceralFat = StockRange(thresholds: [10, 15], categories: [.normal, .high, .veryHigh])
    static let protein = StockRange(thresholds: [16, 20], categories: [.low, .normal, .high])
}

public enum StockBodyType: Int, CaseIterable, Sendable {
    case obese
    case overweight
    case thickSet
    case lackExercise
    case balanced
    case balancedMuscular
    case skinny
    case balancedSkinny
    case skinnyMuscular
}

extension MiFitStockFormulas {
    public func range(for metric: Metric) -> StockRange? {
        switch metric {
        case .bodyMassIndex: .bodyMassIndex
        case .bodyScore: .bodyScore
        case .visceralFatLevel: .visceralFat
        case .proteinPercentage: .protein
        case .bodyFatPercentage:
            fatScale.count == 4 ? StockRange(thresholds: fatScale, categories: [.veryLow, .low, .normal, .high, .veryHigh]) : nil
        case .muscleMass: levels(muscleScale)
        case .boneMass: levels(boneScale)
        case .bodyWaterPercentage: levels([waterScaleLow])
        case .restingEnergy: levels([normalBasalMetabolism])
        default: nil
        }
    }

    private func levels(_ thresholds: [Double]) -> StockRange? {
        switch thresholds.count {
        case 1: StockRange(thresholds: thresholds, categories: [.low, .normal])
        case 2: StockRange(thresholds: thresholds, categories: [.low, .normal, .high])
        default: nil
        }
    }
}
