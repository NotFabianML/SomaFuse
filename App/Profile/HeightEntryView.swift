import SwiftUI

struct HeightEntryView: View {
    let current: Double?
    let save: @MainActor (Double?) async throws -> Void
    let cancel: () -> Void

    @Environment(\.locale) private var locale
    @State private var text = ""
    @State private var message: LocalizedStringResource?
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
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
                    .onChange(of: text) { message = nil }
                } footer: {
                    if let message {
                        Text(message).foregroundStyle(.red)
                    } else {
                        Text("Optional. Used only for BMI. Leave empty to remove it.")
                    }
                }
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
            .onAppear {
                if let current { text = current.formatted(.number.precision(.fractionLength(0...1)).locale(locale)) }
            }
        }
    }

    private func submit() async {
        let centimeters: Double?
        switch DecimalInput.positiveValue(from: text, locale: locale) {
        case .success(let value): centimeters = value
        case .failure(.empty): centimeters = nil
        case .failure(.invalid):
            message = "Enter a valid number."
            return
        case .failure(.notPositive):
            message = "Height must be greater than zero."
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            try await save(centimeters)
        } catch {
            message = "Height could not be saved. Try again."
        }
    }
}
