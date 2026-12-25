import Foundation
import SomaFuseCore

public enum ColeFitter {
    public static let minimumDistinctFrequencies = 5
    public static let maximumRelativeResidual = 0.02
    public static let maximumIterations = 500
    public static let modelVersion = 1
    public static let modelID: Identifier = {
        do { return try Identifier("cole-single-dispersion") } catch { preconditionFailure("static identifier") }
    }()

    public static func fit(_ points: [SpectrumPoint]) throws(SpectrumRejection) -> SpectrumFit {
        let samples = try validatedSamples(points)
        let solution = try solve(samples)
        let parameters = ColeParameters(
            zeroFrequencyResistanceOhms: solution[0],
            infiniteFrequencyResistanceOhms: solution[1],
            relaxationSeconds: exp(solution[2]),
            alpha: solution[3]
        )
        guard parameters.zeroFrequencyResistanceOhms > parameters.infiniteFrequencyResistanceOhms,
              parameters.infiniteFrequencyResistanceOhms > 0,
              parameters.relaxationSeconds.isFinite,
              parameters.alpha > 0, parameters.alpha <= 1 else { throw .nonPhysical }
        let rms = residualRMS(solution, samples)
        let meanMagnitude = samples.map { ($0.real * $0.real + $0.imaginary * $0.imaginary).squareRoot() }.reduce(0, +) / Double(samples.count)
        let relative = rms / meanMagnitude
        guard relative <= maximumRelativeResidual else {
            throw .poorFit(relativeResidual: relative, limit: maximumRelativeResidual)
        }
        return SpectrumFit(
            modelID: modelID,
            modelVersion: modelVersion,
            parameters: parameters,
            residualRMSOhms: rms,
            relativeResidual: relative,
            frequencyCount: samples.count
        )
    }
}

private struct Sample {
    let frequencyHertz: Double
    let real: Double
    let imaginary: Double
}

private func validatedSamples(_ points: [SpectrumPoint]) throws(SpectrumRejection) -> [Sample] {
    guard points.allSatisfy({ $0.frequencyHertz.isFinite && $0.resistanceOhms.isFinite && ($0.reactanceOhms?.isFinite ?? true) }) else {
        throw .nonFinite
    }
    guard points.allSatisfy({ $0.reactanceOhms != nil }) else { throw .missingPhase }
    guard points.allSatisfy({ $0.frequencyHertz > 0 && $0.resistanceOhms > 0 }) else { throw .nonPhysical }
    let distinct = Set(points.map(\.frequencyHertz)).count
    guard distinct > 1 else { throw .singleFrequency }
    guard distinct >= ColeFitter.minimumDistinctFrequencies else {
        throw .insufficientFrequencies(distinct: distinct, required: ColeFitter.minimumDistinctFrequencies)
    }
    return points
        .map { Sample(frequencyHertz: $0.frequencyHertz, real: $0.resistanceOhms, imaginary: $0.reactanceOhms ?? 0) }
        .sorted { $0.frequencyHertz < $1.frequencyHertz }
}

private func parameters(_ vector: [Double]) -> ColeParameters {
    ColeParameters(
        zeroFrequencyResistanceOhms: vector[0],
        infiniteFrequencyResistanceOhms: vector[1],
        relaxationSeconds: exp(vector[2]),
        alpha: vector[3]
    )
}

private func residuals(_ vector: [Double], _ samples: [Sample]) -> [Double] {
    let model = parameters(vector)
    return samples.flatMap { sample -> [Double] in
        let predicted = ColeModel.impedance(model, frequencyHertz: sample.frequencyHertz)
        return [predicted.real - sample.real, predicted.imaginary - sample.imaginary]
    }
}

private func residualRMS(_ vector: [Double], _ samples: [Sample]) -> Double {
    let values = residuals(vector, samples)
    let squares = values.reduce(0) { $0 + $1 * $1 }
    return (squares / Double(values.count)).squareRoot()
}

private func initialGuess(_ samples: [Sample]) -> [Double] {
    let lowest = samples.first!
    let highest = samples.last!
    let peak = samples.min { $0.imaginary < $1.imaginary }!
    let relaxation = 1 / (2 * Double.pi * peak.frequencyHertz)
    return [lowest.real * 1.05, highest.real * 0.95, log(relaxation), 0.8]
}

private func solve(_ samples: [Sample]) throws(SpectrumRejection) -> [Double] {
    var current = initialGuess(samples)
    var cost = squaredNorm(residuals(current, samples))
    var damping = 1e-3
    for _ in 0..<ColeFitter.maximumIterations {
        let base = residuals(current, samples)
        let jacobian = numericJacobian(current, samples)
        var normal = Array(repeating: Array(repeating: 0.0, count: 4), count: 4)
        var gradient = Array(repeating: 0.0, count: 4)
        for row in 0..<base.count {
            for i in 0..<4 {
                gradient[i] += jacobian[row][i] * base[row]
                for j in 0..<4 { normal[i][j] += jacobian[row][i] * jacobian[row][j] }
            }
        }
        var improved = false
        while damping < 1e12 {
            var damped = normal
            for i in 0..<4 { damped[i][i] += damping * max(normal[i][i], 1e-12) }
            guard let step = solveLinear(damped, gradient.map { -$0 }) else { damping *= 10; continue }
            let candidate = zip(current, step).map { $0 + $1 }
            let candidateCost = squaredNorm(residuals(candidate, samples))
            if candidateCost.isFinite, candidateCost < cost, withinSearchBounds(candidate, samples) {
                let relativeGain = (cost - candidateCost) / max(cost, 1e-300)
                current = candidate
                cost = candidateCost
                damping = max(damping / 10, 1e-12)
                improved = true
                if relativeGain < 1e-9 { return current }
                break
            }
            damping *= 10
        }
        if !improved { return current }
    }
    throw .nonConvergence
}

private func withinSearchBounds(_ vector: [Double], _ samples: [Sample]) -> Bool {
    let ceiling = 10 * samples.map(\.real).max()!
    return vector[0] <= ceiling && vector[1] > 0 && vector[3] >= 0.05 && vector[3] <= 1.5
}

private func squaredNorm(_ values: [Double]) -> Double {
    values.reduce(0) { $0 + $1 * $1 }
}

private func numericJacobian(_ vector: [Double], _ samples: [Sample]) -> [[Double]] {
    var columns: [[Double]] = []
    for index in 0..<4 {
        let step = 1e-6 * max(abs(vector[index]), 1)
        var up = vector
        var down = vector
        up[index] += step
        down[index] -= step
        let high = residuals(up, samples)
        let low = residuals(down, samples)
        columns.append(zip(high, low).map { ($0 - $1) / (2 * step) })
    }
    return (0..<columns[0].count).map { row in columns.map { $0[row] } }
}

private func solveLinear(_ matrix: [[Double]], _ vector: [Double]) -> [Double]? {
    let size = vector.count
    var augmented = zip(matrix, vector).map { $0 + [$1] }
    for column in 0..<size {
        guard let pivot = (column..<size).max(by: { abs(augmented[$0][column]) < abs(augmented[$1][column]) }),
              abs(augmented[pivot][column]) > 1e-300 else { return nil }
        augmented.swapAt(column, pivot)
        for row in (column + 1)..<size where row < size {
            let factor = augmented[row][column] / augmented[column][column]
            for k in column...size { augmented[row][k] -= factor * augmented[column][k] }
        }
    }
    var solution = Array(repeating: 0.0, count: size)
    for row in stride(from: size - 1, through: 0, by: -1) {
        var sum = augmented[row][size]
        for k in (row + 1)..<size where k < size { sum -= augmented[row][k] * solution[k] }
        solution[row] = sum / augmented[row][row]
    }
    return solution.allSatisfy(\.isFinite) ? solution : nil
}
