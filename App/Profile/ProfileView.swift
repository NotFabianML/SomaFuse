import enum SomaFuseCore.BiologicalSex
import SomaFuseStorage
import SwiftUI

struct ProfileView: View {
    let model: AppModel
    @AppStorage(DisplayUnit.storageKey) private var displayUnit = DisplayUnit.localeDefault
    @State private var editingHeight = false
    @State private var editingBirthDate = false
    @State private var sexFailed = false
    @State private var exportRequest: ExportRequest?
    @State private var confirmingErase = false
    @State private var eraseFailed = false

    var body: some View {
        NavigationStack {
            Form {
                if model.state == .unavailable {
                    Section { ErrorLabel(message: "Local storage could not be opened. Existing readings were not changed.") }
                }
                Section {
                    Button { editingHeight = true } label: {
                        LabeledContent("Height") { heightText }
                    }
                    .accessibilityIdentifier("edit-height")
                    Button { editingBirthDate = true } label: {
                        LabeledContent("Birth date") { birthDateText }
                    }
                    .accessibilityIdentifier("edit-birth-date")
                    Picker("Sex used by equations", selection: sexBinding) {
                        Text("Not set").tag(BiologicalSex?.none)
                        Text("Female").tag(BiologicalSex?.some(.female))
                        Text("Male").tag(BiologicalSex?.some(.male))
                    }
                    .accessibilityIdentifier("sex-picker")
                    Picker("Units", selection: $displayUnit) {
                        ForEach(DisplayUnit.allCases) { unit in
                            Text(unit.label).tag(unit)
                        }
                    }
                    .accessibilityIdentifier("units-picker")
                } header: {
                    Text("Profile").foregroundStyle(.mutedText)
                } footer: {
                    if sexFailed {
                        ErrorLabel(message: "Sex could not be saved. Try again.")
                    } else {
                        Text("Used only to compute research estimates in Lab. Stored on this iPhone.").foregroundStyle(.mutedText)
                    }
                }
                .disabled(model.state != .ready)
                healthSection
                    .disabled(model.state != .ready)
                Section {
                    Button("Export JSON", systemImage: "curlybraces") { exportRequest = ExportRequest(format: .json) }
                    Button("Export CSV", systemImage: "tablecells") { exportRequest = ExportRequest(format: .csv) }
                } header: {
                    Text("Your data").foregroundStyle(.mutedText)
                } footer: {
                    Text("Exports are created on this iPhone and shared only where you choose.").foregroundStyle(.mutedText)
                }
                .disabled(model.state != .ready)
                Section {
                    Button("Erase all local data", systemImage: "trash", role: .destructive) { confirmingErase = true }
                        .accessibilityIdentifier("erase-all")
                } footer: {
                    if eraseFailed {
                        ErrorLabel(message: "Local data could not be erased. Try again.")
                    } else {
                        Text("Removes readings, profile and pending exports from this iPhone. Records in Apple Health and files you shared stay where they are.").foregroundStyle(.mutedText)
                    }
                }
                .disabled(model.state == .loading)
            }
            .navigationTitle("Profile")
            .sheet(isPresented: $editingHeight) {
                HeightEntryView(
                    current: model.heightCentimeters,
                    save: { centimeters in
                        try await model.saveHeight(centimeters)
                        editingHeight = false
                    },
                    cancel: { editingHeight = false }
                )
            }
            .sheet(isPresented: $editingBirthDate) {
                BirthDateEntryView(
                    current: model.birthDate,
                    save: { birthDate in
                        try await model.saveBirthDate(birthDate)
                        editingBirthDate = false
                    },
                    cancel: { editingBirthDate = false }
                )
            }
            .sheet(item: $exportRequest) { request in
                ExportView(model: model, format: request.format) { exportRequest = nil }
            }
            .confirmationDialog("Erase all local data?", isPresented: $confirmingErase, titleVisibility: .visible) {
                Button("Erase", role: .destructive) { Task { await erase() } }
            } message: {
                Text("This cannot be undone.")
            }
        }
    }

    private var health: HealthConnection { model.health }

    private var healthSection: some View {
        Section {
            if health.isConnected {
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityHidden(true)
                    Text("Apple Health connected")
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("health-connected")
            } else {
                Button { Task { await health.connect() } } label: {
                    HStack {
                        Image(systemName: "heart.text.square").accessibilityHidden(true)
                        Text("Connect Apple Health")
                    }
                }
                .accessibilityIdentifier("health-connect")
            }
            Text(healthStatus)
                .font(.footnote)
                .foregroundStyle(.mutedText)
                .accessibilityIdentifier("health-status")
            Toggle(
                "Save scale weights to Apple Health",
                isOn: Binding(get: { health.exportEnabled }, set: { enabled in Task { await health.setExport(enabled) } })
            )
            .accessibilityIdentifier("health-export")
            if let problem = health.exportProblem {
                ErrorLabel(message: exportProblemText(problem)).font(.footnote)
            }
        } header: {
            Text("Apple Health").foregroundStyle(.mutedText)
        } footer: {
            Text("Optional. SomaFuse reads workouts and sleep only to show context, and saves only scale weights you confirm, never manual readings. Change access in the Health app.").foregroundStyle(.mutedText)
        }
    }

    private var healthStatus: LocalizedStringResource {
        switch health.status {
        case .notConnected: "Not connected. SomaFuse works fully without Apple Health."
        case .connected: "Access requested. Workouts you allow appear as flags on Trends."
        case .unavailable: "Apple Health is not available on this device."
        case .notAuthorized: "Apple Health access was not granted. You can change it in the Health app."
        }
    }

    private func exportProblemText(_ problem: HealthConnection.ExportProblem) -> LocalizedStringResource {
        switch problem {
        case .unavailable: "Apple Health is not available on this device."
        case .writeFailed: "SomaFuse could not save your last weight to Apple Health. It will try again the next time you open the app."
        case .notAuthorized: "SomaFuse could not get permission to save to Apple Health. Nothing was saved. You can change it in the Health app."
        }
    }

    @ViewBuilder
    private var heightText: some View {
        if let centimeters = model.heightCentimeters {
            HeightText(centimeters: centimeters)
        } else {
            Text("Not set")
        }
    }

    @ViewBuilder
    private var birthDateText: some View {
        if let birthDate = model.birthDate {
            Text(birthDate, format: BirthDateEntryView.displayStyle)
        } else {
            Text("Not set")
        }
    }

    private var sexBinding: Binding<BiologicalSex?> {
        Binding(
            get: { model.sex },
            set: { sex in
                Task {
                    do {
                        try await model.saveSex(sex)
                        sexFailed = false
                    } catch {
                        sexFailed = true
                    }
                }
            }
        )
    }

    private func erase() async {
        eraseFailed = false
        do {
            try await model.eraseAll()
            eraseFailed = false
        } catch {
            eraseFailed = true
        }
    }
}

private struct ExportRequest: Identifiable {
    let format: ExportFormat
    var id: ExportFormat { format }
}
