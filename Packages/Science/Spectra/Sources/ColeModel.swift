import Foundation

struct ComplexImpedance {
    let real: Double
    let imaginary: Double
}

enum ColeModel {
    static func impedance(_ parameters: ColeParameters, frequencyHertz: Double) -> ComplexImpedance {
        let angularTau = 2 * Double.pi * frequencyHertz * parameters.relaxationSeconds
        let magnitude = pow(angularTau, parameters.alpha)
        let phase = parameters.alpha * Double.pi / 2
        let denominatorReal = 1 + magnitude * cos(phase)
        let denominatorImaginary = magnitude * sin(phase)
        let denominator = denominatorReal * denominatorReal + denominatorImaginary * denominatorImaginary
        let span = parameters.zeroFrequencyResistanceOhms - parameters.infiniteFrequencyResistanceOhms
        return ComplexImpedance(
            real: parameters.infiniteFrequencyResistanceOhms + span * denominatorReal / denominator,
            imaginary: -span * denominatorImaginary / denominator
        )
    }
}
