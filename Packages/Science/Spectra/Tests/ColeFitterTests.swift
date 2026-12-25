import Foundation
import Testing
@testable import SomaFuseSpectra

private let truth = ColeParameters(
    zeroFrequencyResistanceOhms: 700,
    infiniteFrequencyResistanceOhms: 450,
    relaxationSeconds: 1 / (2 * Double.pi * 40_000),
    alpha: 0.75
)
private let frequencies: [Double] = [1_000, 3_000, 5_000, 10_000, 20_000, 50_000, 100_000, 200_000, 500_000, 1_000_000]

private func spectrum(
    _ parameters: ColeParameters = truth,
    noiseFraction: Double = 0,
    frequencies: [Double] = frequencies
) -> [SpectrumPoint] {
    frequencies.enumerated().map { index, frequency in
        let impedance = ColeModel.impedance(parameters, frequencyHertz: frequency)
        let wobble = noiseFraction * sin(Double(index) * 2.3 + 0.4)
        let wobbleReactance = noiseFraction * cos(Double(index) * 1.7 + 0.9)
        return SpectrumPoint(
            frequencyHertz: frequency,
            resistanceOhms: impedance.real * (1 + wobble),
            reactanceOhms: impedance.imaginary * (1 + wobbleReactance)
        )
    }
}

private func rejection(of points: [SpectrumPoint]) -> SpectrumRejection? {
    do { _ = try ColeFitter.fit(points); return nil } catch { return error }
}

@Test func recoversKnownParameters() throws {
    let fit = try ColeFitter.fit(spectrum())
    #expect(abs(fit.parameters.zeroFrequencyResistanceOhms - 700) < 0.5)
    #expect(abs(fit.parameters.infiniteFrequencyResistanceOhms - 450) < 0.5)
    #expect(abs(fit.parameters.characteristicFrequencyHertz - 40_000) < 200)
    #expect(abs(fit.parameters.alpha - 0.75) < 0.005)
    #expect(fit.residualRMSOhms < 0.01)
    #expect(fit.modelID.rawValue == "cole-single-dispersion")
    #expect(fit.modelVersion == 1)
    #expect(fit.frequencyCount == frequencies.count)
}

@Test func acceptsModestNoise() throws {
    let fit = try ColeFitter.fit(spectrum(noiseFraction: 0.004))
    #expect(fit.relativeResidual < ColeFitter.maximumRelativeResidual)
    #expect(abs(fit.parameters.zeroFrequencyResistanceOhms - 700) < 25)
    #expect(abs(fit.parameters.alpha - 0.75) < 0.1)
}

@Test func rejectsTwoDispersionSpectrumAsPoorFit() {
    let slow = ColeParameters(zeroFrequencyResistanceOhms: 900, infiniteFrequencyResistanceOhms: 600, relaxationSeconds: 1 / (2 * Double.pi * 2_000), alpha: 0.95)
    let fast = ColeParameters(zeroFrequencyResistanceOhms: 600, infiniteFrequencyResistanceOhms: 400, relaxationSeconds: 1 / (2 * Double.pi * 400_000), alpha: 0.95)
    let points = frequencies.map { frequency -> SpectrumPoint in
        let first = ColeModel.impedance(slow, frequencyHertz: frequency)
        let second = ColeModel.impedance(fast, frequencyHertz: frequency)
        return SpectrumPoint(frequencyHertz: frequency, resistanceOhms: first.real + second.real - 600, reactanceOhms: first.imaginary + second.imaginary)
    }
    guard case .poorFit = rejection(of: points) else { Issue.record("got \(String(describing: rejection(of: points)))"); return }
}

@Test func rejectsPatternlessSpectrum() {
    let values: [(Double, Double)] = [(520, -90), (700, -10), (480, -150), (690, -30), (500, -5), (650, -120), (455, -60), (710, -140), (470, -20), (600, -80)]
    let points = zip(frequencies, values).map { SpectrumPoint(frequencyHertz: $0, resistanceOhms: $1.0, reactanceOhms: $1.1) }
    let reason = rejection(of: points)
    #expect(reason != nil)
}

@Test func rejectsSingleFrequency() {
    let points = (0..<6).map { _ in SpectrumPoint(frequencyHertz: 50_000, resistanceOhms: 500, reactanceOhms: -60) }
    #expect(throws: SpectrumRejection.singleFrequency) { try ColeFitter.fit(points) }
}

@Test func rejectsTooFewFrequencies() {
    let points = spectrum(frequencies: [5_000, 50_000, 500_000])
    #expect(throws: SpectrumRejection.insufficientFrequencies(distinct: 3, required: 5)) { try ColeFitter.fit(points) }
}

@Test func rejectsMissingPhase() {
    var points = spectrum()
    points[4] = SpectrumPoint(frequencyHertz: points[4].frequencyHertz, resistanceOhms: points[4].resistanceOhms, reactanceOhms: nil)
    #expect(throws: SpectrumRejection.missingPhase) { try ColeFitter.fit(points) }
}

@Test func rejectsNonFiniteValues() {
    var points = spectrum()
    points[2] = SpectrumPoint(frequencyHertz: points[2].frequencyHertz, resistanceOhms: .nan, reactanceOhms: points[2].reactanceOhms)
    #expect(throws: SpectrumRejection.nonFinite) { try ColeFitter.fit(points) }
}
