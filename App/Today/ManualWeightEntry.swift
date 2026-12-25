import Foundation

enum ManualWeightUnit: String, CaseIterable, Identifiable, Hashable, Sendable {
    case kilogram
    case pound

    var id: Self { self }

    var label: LocalizedStringResource {
        switch self {
        case .kilogram: "kg"
        case .pound: "lb"
        }
    }

    var accessibilityLabel: LocalizedStringResource {
        switch self {
        case .kilogram: "Kilograms"
        case .pound: "Pounds"
        }
    }
}

struct ManualWeightEntry: Hashable, Sendable {
    let value: Double
    let unit: ManualWeightUnit
}

enum ManualWeightError: Error, Hashable {
    case empty
    case invalid
    case notPositive
    case saveFailed

    var message: LocalizedStringResource {
        switch self {
        case .empty: "Enter a weight."
        case .invalid: "Enter a valid number."
        case .notPositive: "Weight must be greater than zero."
        case .saveFailed: "The reading could not be saved. Try again."
        }
    }
}

enum ManualWeightParser {
    static func parse(_ text: String, locale: Locale) -> Result<Double, ManualWeightError> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failure(.empty) }
        // Whole input must be a plain localized decimal: optional sign, ASCII digits,
        // at most one locale decimal separator. Rejects group separators, exponents, and trailing text.
        let separator = locale.decimalSeparator ?? "."
        var unsigned = Substring(trimmed)
        if let first = unsigned.first, first == "+" || first == "-" { unsigned = unsigned.dropFirst() }
        let isPlain = unsigned.allSatisfy { ($0.isASCII && $0.isNumber) || String($0) == separator }
            && unsigned.components(separatedBy: separator).count <= 2
            && unsigned.contains(where: \.isNumber)
        guard isPlain else { return .failure(.invalid) }
        let strategy = FloatingPointFormatStyle<Double>(locale: locale).parseStrategy
        guard let value = try? strategy.parse(trimmed), value.isFinite else { return .failure(.invalid) }
        guard value > 0 else { return .failure(.notPositive) }
        return .success(value)
    }
}
