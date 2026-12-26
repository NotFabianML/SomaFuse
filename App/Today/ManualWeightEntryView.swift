import SomaFuseCore
import SwiftUI

struct ManualWeightEntryView: View {
    let save: @MainActor (ManualWeightEntry) async throws -> Void
    let cancel: () -> Void

    @Environment(\.locale) private var locale
    @State private var text = ""
    @Environment(\.displayUnit) private var displayUnit
    @State private var chosenUnit: MeasurementUnit?
    @State private var message: LocalizedStringResource?
    @State private var confirmed = false
    @State private var isSaving = false
    @FocusState private var weightFocused: Bool

    private var unit: Binding<MeasurementUnit> {
        Binding(get: { chosenUnit ?? displayUnit.measurementUnit }, set: { chosenUnit = $0 })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Weight", text: $text)
                        .keyboardType(.decimalPad)
                        .focused($weightFocused)
                        .accessibilityIdentifier("manual-weight-field")
                        .disabled(isSaving)
                        .onChange(of: text) { message = liveMessage }
                    Picker("Unit", selection: unit) {
                        ForEach(MeasurementUnit.manualWeightUnits, id: \.self) { unit in
                            Text(verbatim: unit.mass?.name(.short, locale: locale) ?? unit.rawValue)
                                .accessibilityLabel(unit.mass?.name(.long, locale: locale) ?? unit.rawValue)
                                .tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(isSaving)
                } footer: {
                    if let message {
                        ErrorLabel(message: message)
                            .accessibilityIdentifier("manual-weight-error")
                    }
                }

                Section {
                    Toggle("This reading is mine", isOn: $confirmed)
                        .disabled(isSaving)
                } footer: {
                    Text("Turn on to confirm this reading is yours.")
                }
            }
            .navigationTitle("Manual reading")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: cancel)
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save reading") { Task { await submit() } }
                            .disabled(!canSave)
                            .accessibilityIdentifier("manual-weight-save")
                    }
                }
            }
            .interactiveDismissDisabled(isSaving)
            .onAppear { weightFocused = true }
        }
    }

    private var liveMessage: LocalizedStringResource? {
        guard !text.isEmpty, case .failure(let failure) = DecimalInput.positiveValue(from: text, locale: locale) else { return nil }
        return failure.weightMessage
    }

    private var canSave: Bool {
        guard confirmed, case .success = DecimalInput.positiveValue(from: text, locale: locale) else { return false }
        return true
    }

    private func submit() async {
        guard !isSaving, confirmed else { return }
        switch DecimalInput.positiveValue(from: text, locale: locale) {
        case .failure(let failure):
            message = failure.weightMessage
        case .success(let value):
            isSaving = true
            message = nil
            defer { isSaving = false }
            do {
                try await save(ManualWeightEntry(value: value, unit: unit.wrappedValue))
            } catch is CancellationError {
            } catch {
                message = "The reading could not be saved. Try again."
            }
        }
    }
}
