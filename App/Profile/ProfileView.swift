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
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Form {
                aboutYouSection
                    .disabled(model.state != .ready)
                unitsSection
                    .disabled(model.state != .ready)
                healthSection
                    .disabled(model.state != .ready)
                reminderSection
                watchSection
                dataSection
            }
            .navigationTitle("Profile")
            .sectionAccent(Accent.profile)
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

    private var aboutYouSection: some View {
        Section {
            Button { editingHeight = true } label: {
                LabeledContent("Height") { heightText }
            }
            .foregroundStyle(.primary)
            .accessibilityIdentifier("edit-height")
            Button { editingBirthDate = true } label: {
                LabeledContent("Birth date") { birthDateText }
            }
            .foregroundStyle(.primary)
            .accessibilityIdentifier("edit-birth-date")
            Picker("Sex", selection: sexBinding) {
                Text("Not set").tag(BiologicalSex?.none)
                Text("Female").tag(BiologicalSex?.some(.female))
                Text("Male").tag(BiologicalSex?.some(.male))
            }
            .accessibilityIdentifier("sex-picker")
        } header: {
            Text("About you").foregroundStyle(.tint)
        } footer: {
            if sexFailed {
                ErrorLabel(message: "Sex could not be saved. Try again.")
            } else {
                Text("Used only on this iPhone to calculate estimates.").foregroundStyle(.mutedText)
            }
        }
    }

    private var unitsSection: some View {
        Section {
            Picker("Show weight in", selection: $displayUnit) {
                ForEach(DisplayUnit.allCases) { unit in
                    Text(unit.label).tag(unit)
                }
            }
            .accessibilityIdentifier("units-picker")
            .onChange(of: displayUnit) { model.watch.resend() }
        } header: {
            Text("Units").foregroundStyle(.tint)
        }
    }

    private var reminderSection: some View {
        let reminders = model.reminders
        return Section {
            Toggle(
                "Weekly weigh-in reminder",
                isOn: Binding(get: { reminders.isEnabled }, set: { enabled in Task { await reminders.setEnabled(enabled) } })
            )
            .accessibilityIdentifier(reminderToggleIdentifier)
            if reminders.isEnabled {
                Picker("Day", selection: Binding(get: { reminders.weekday }, set: { day in Task { await reminders.setWeekday(day) } })) {
                    ForEach(orderedWeekdays, id: \.self) { day in
                        Text(Calendar.current.weekdaySymbols[day - 1]).tag(day)
                    }
                }
                .accessibilityIdentifier("reminder-day")
                DatePicker("Time", selection: reminderTime, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("reminder-time")
            }
            if reminders.permissionDenied {
                ErrorLabel(message: "Notifications are off for SomaFuse. Turn them on in Settings to use reminders.")
                    .font(.footnote)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .accessibilityIdentifier("reminder-open-settings")
            }
        } header: {
            Text("Reminders").foregroundStyle(.tint)
        } footer: {
            Text("A notification that says it is time to weigh in. It never shows your readings.").foregroundStyle(.mutedText)
        }
    }

    private var watchSection: some View {
        let watch = model.watch
        return Section {
            Toggle("Show on Apple Watch", isOn: Binding(get: { watch.isEnabled }, set: { watch.setEnabled($0) }))
                .accessibilityIdentifier("watch-share")
        } header: {
            Text("Apple Watch").foregroundStyle(.tint)
        } footer: {
            Text("Share your latest weigh-in and weight change with your Apple Watch.").foregroundStyle(.mutedText)
        }
    }

    private var reminderToggleIdentifier: String {
        #if DEBUG
        model.reminders.hasPendingRequest ? "reminder-toggle-pending" : "reminder-toggle-idle"
        #else
        "reminder-toggle"
        #endif
    }

    private var orderedWeekdays: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    private var reminderTime: Binding<Date> {
        let reminders = model.reminders
        return Binding(
            get: {
                Calendar.current.date(bySettingHour: reminders.minuteOfDay / 60, minute: reminders.minuteOfDay % 60, second: 0, of: .now) ?? .now
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                Task { await reminders.setMinuteOfDay((parts.hour ?? 0) * 60 + (parts.minute ?? 0)) }
            }
        )
    }

    private var dataSection: some View {
        Section {
            if model.state == .unavailable {
                ErrorLabel(message: "Local storage could not be opened. Existing readings were not changed.")
            }
            Button { exportRequest = ExportRequest(format: .json) } label: { iconLabel("Export JSON", systemImage: "curlybraces") }
                .disabled(model.state != .ready)
            Button { exportRequest = ExportRequest(format: .csv) } label: { iconLabel("Export CSV", systemImage: "tablecells") }
                .disabled(model.state != .ready)
            Button(role: .destructive) { confirmingErase = true } label: { iconLabel("Erase all local data", systemImage: "trash") }
                .accessibilityIdentifier("erase-all")
                .disabled(model.state == .loading)
        } header: {
            Text("Your data").foregroundStyle(.tint)
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Exports are created on this iPhone and shared only where you choose.")
                if eraseFailed {
                    ErrorLabel(message: "Local data could not be erased. Try again.")
                } else {
                    Text("Erasing removes your readings and profile from this iPhone. Apple Health and files you shared are not changed.")
                }
            }
            .foregroundStyle(.mutedText)
        }
    }

    private func iconLabel(_ title: LocalizedStringResource, systemImage: String) -> some View {
        HStack {
            Image(systemName: systemImage).foregroundStyle(.tint).accessibilityHidden(true)
            Text(title)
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
                if health.needsAdditionalAccess {
                    Button { Task { await health.connect() } } label: {
                        iconLabel("Allow energy and heart rate", systemImage: "heart.text.square")
                    }
                    .accessibilityIdentifier("health-allow-more")
                }
            } else if health.isConnecting {
                HStack {
                    ProgressView().accessibilityHidden(true)
                    Text("Connecting to Apple Health…")
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("health-connecting")
            } else {
                Button { Task { await health.connect() } } label: {
                    iconLabel("Connect Apple Health", systemImage: "heart.text.square")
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
            .disabled(health.isConnecting)
            .accessibilityIdentifier("health-export")
            if let problem = health.exportProblem {
                ErrorLabel(message: exportProblemText(problem)).font(.footnote)
            }
        } header: {
            Text("Apple Health").foregroundStyle(.tint)
        } footer: {
            Text("SomaFuse saves only the weights you confirm from your scale. Manual readings and estimates are never written. You can change access in the Health app.").foregroundStyle(.mutedText)
        }
    }

    private var healthStatus: LocalizedStringResource {
        switch health.status {
        case .notConnected: "Not connected. SomaFuse works fully without Apple Health."
        case .connected: "Connected. Workouts you allow appear on Trends."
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
