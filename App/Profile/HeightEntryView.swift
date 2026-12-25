import SwiftUI

struct HeightEntryView: View {
    let current: Double?
    let save: @MainActor (Double?) async throws -> Void
    let cancel: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.displayUnit) private var displayUnit
    @State private var text = ""
    @State private var inchesText = ""
    @State private var message: LocalizedStringResource?
    @State private var isSaving = false

    private var isImperial: Bool { displayUnit == .pound }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if isImperial {
                        field("Feet", text: $text, unit: "ft", identifier: "height-feet")
                        field("Inches", text: $inchesText, unit: "in", identifier: "height-inches")
                    } else {
                        LabeledContent("Height") {
                            HStack {
                                TextField("Height", text: $text)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .accessibilityIdentifier("height-field")
                                Text("cm").foregroundStyle(.mutedText)
                            }
                        }
                        .disabled(isSaving)
                    }
                } footer: {
                    if let message {
                        ErrorLabel(message: message)
                    } else {
                        Text("Optional. Used only for BMI. Leave empty to remove it.")
                    }
                }
                .onChange(of: text) { message = nil }
                .onChange(of: inchesText) { message = nil }
            }
            .navigationTitle("Height")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: cancel).disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await submit() } }
                        .disabled(isSaving)
                        .accessibilityIdentifier("height-save")
                }
            }
            .interactiveDismissDisabled(isSaving)
            .onAppear(perform: fill)
        }
    }

    private func field(_ title: LocalizedStringKey, text: Binding<String>, unit: String, identifier: String) -> some View {
        LabeledContent(title) {
            HStack {
                TextField(title, text: text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier(identifier)
                Text(verbatim: unit).foregroundStyle(.mutedText)
            }
        }
        .disabled(isSaving)
    }

    private func fill() {
        guard let current else { return }
        let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1)).locale(locale)
        if isImperial {
            let parts = ImperialHeight.split(centimeters: current)
            text = parts.feet.formatted(number)
            inchesText = parts.inches.formatted(number)
        } else {
            text = current.formatted(number)
        }
    }

    private func centimeters() -> Result<Double?, DecimalInputError> {
        guard isImperial else {
            return DecimalInput.positiveValue(from: text, locale: locale).map(Optional.some).flatMapError { $0 == .empty ? .success(nil) : .failure($0) }
        }
        if text.isEmpty && inchesText.isEmpty { return .success(nil) }
        return amount(text).flatMap { feet in
            amount(inchesText).flatMap { inches in
                let total = ImperialHeight.centimeters(feet: feet, inches: inches)
                return total > 0 ? .success(total) : .failure(.notPositive)
            }
        }
    }

    private func amount(_ text: String) -> Result<Double, DecimalInputError> {
        DecimalInput.nonNegativeValue(from: text, locale: locale).flatMapError { $0 == .empty ? .success(0) : .failure($0) }
    }

    private func submit() async {
        let centimeters: Double?
        switch self.centimeters() {
        case .success(let value): centimeters = value
        case .failure(.invalid):
            message = "Enter a valid number."
            return
        case .failure:
            message = "Height must be greater than zero."
            return
        }
        isSaving = true
        message = nil
        defer { isSaving = false }
        do {
            try await save(centimeters)
        } catch {
            message = "Height could not be saved. Try again."
        }
    }
}
