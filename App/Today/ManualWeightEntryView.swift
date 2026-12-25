import SomaFuseCore
import SwiftUI

struct ManualWeightEntryView: View {
    let save: @MainActor (ManualWeightEntry) async throws -> Void
    let cancel: () -> Void

    @Environment(\.locale) private var locale
    @State private var text = ""
    @State private var unit = MeasurementUnit.kilogram
    @State private var message: LocalizedStringResource?
    @State private var confirmed = false
    @State private var isSaving = false
    @FocusState private var weightFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Weight", text: $text)
                        .keyboardType(.decimalPad)
                        .focused($weightFocused)
                        .accessibilityIdentifier("manual-weight-field")
                        .disabled(isSaving)
                        .onChange(of: text) { message = nil }
                    Picker("Unit", selection: $unit) {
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
                        Text(message)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("manual-weight-error")
                    }
                }

                Section {
                    Toggle("This reading is mine", isOn: $confirmed)
                        .disabled(isSaving)
                }

                Section {
                    Button {
                        Task { await submit() }
                    } label: {
                        if isSaving {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Save reading")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(!confirmed || isSaving)
                    .accessibilityIdentifier("manual-weight-save")
                }
            }
            .navigationTitle("Manual reading")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: cancel)
                        .disabled(isSaving)
                }
            }
            .interactiveDismissDisabled(isSaving)
            .onAppear { weightFocused = true }
        }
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
                try await save(ManualWeightEntry(value: value, unit: unit))
            } catch is CancellationError {
            } catch {
                message = "The reading could not be saved. Try again."
            }
        }
    }
}
