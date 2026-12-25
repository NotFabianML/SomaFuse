import SwiftUI

struct ManualWeightEntryView: View {
    let save: @MainActor (ManualWeightEntry) async throws -> Void
    let cancel: () -> Void

    @Environment(\.locale) private var locale
    @State private var text = ""
    @State private var unit = ManualWeightUnit.kilogram
    @State private var error: ManualWeightError?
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
                        .disabled(isSaving)
                        .onChange(of: text) { error = nil }
                    Picker("Unit", selection: $unit) {
                        ForEach(ManualWeightUnit.allCases) { unit in
                            Text(unit.label)
                                .accessibilityLabel(Text(unit.accessibilityLabel))
                                .tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(isSaving)
                } footer: {
                    if let error {
                        Text(error.message)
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
        switch ManualWeightParser.parse(text, locale: locale) {
        case .failure(let failure):
            error = failure
        case .success(let value):
            isSaving = true
            error = nil
            defer { isSaving = false }
            do {
                try await save(ManualWeightEntry(value: value, unit: unit))
            } catch is CancellationError {
            } catch {
                self.error = .saveFailed
            }
        }
    }
}
