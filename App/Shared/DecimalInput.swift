import Foundation

enum DecimalInputError: Error, Hashable {
    case empty
    case invalid
    case notPositive
}

enum DecimalInput {
    static func positiveValue(from text: String, locale: Locale) -> Result<Double, DecimalInputError> {
        nonNegativeValue(from: text, locale: locale).flatMap { $0 > 0 ? .success($0) : .failure(.notPositive) }
    }

    static func nonNegativeValue(from text: String, locale: Locale) -> Result<Double, DecimalInputError> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failure(.empty) }
        guard isPlainDecimal(trimmed, separator: locale.decimalSeparator ?? ".") else { return .failure(.invalid) }
        let strategy = FloatingPointFormatStyle<Double>(locale: locale).parseStrategy
        guard let value = try? strategy.parse(trimmed), value.isFinite else { return .failure(.invalid) }
        guard value >= 0 else { return .failure(.notPositive) }
        return .success(value)
    }

    private static func isPlainDecimal(_ text: String, separator: String) -> Bool {
        var digits = Substring(text)
        if let sign = digits.first, sign == "+" || sign == "-" { digits = digits.dropFirst() }
        return digits.allSatisfy { ($0.isASCII && $0.isNumber) || String($0) == separator }
            && digits.components(separatedBy: separator).count <= 2
            && digits.contains(where: \.isNumber)
    }
}
