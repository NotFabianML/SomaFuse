import SomaFuseStorage
import SwiftUI

struct ProfileView: View {
    let model: AppModel
    @State private var editingHeight = false
    @State private var exportRequest: ExportRequest?
    @State private var confirmingErase = false
    @State private var eraseFailed = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Profile") {
                    Button { editingHeight = true } label: {
                        LabeledContent("Height") { heightText }
                    }
                    .accessibilityIdentifier("edit-height")
                }
                Section {
                    Button("Export JSON", systemImage: "curlybraces") { exportRequest = ExportRequest(format: .json) }
                    Button("Export CSV", systemImage: "tablecells") { exportRequest = ExportRequest(format: .csv) }
                } header: {
                    Text("Your data")
                } footer: {
                    Text("Exports are created on this iPhone and shared only where you choose.")
                }
                Section {
                    Button("Erase all local data", systemImage: "trash", role: .destructive) { confirmingErase = true }
                        .accessibilityIdentifier("erase-all")
                } footer: {
                    if eraseFailed {
                        Text("Local data could not be erased. Try again.").foregroundStyle(.red)
                    } else {
                        Text("Removes readings, profile and pending exports from this iPhone. Records in Apple Health and files you shared stay where they are.")
                    }
                }
            }
            .disabled(model.state != .ready)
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

    private var heightText: Text {
        guard let centimeters = model.heightCentimeters else { return Text("Not set") }
        return Text(Measurement(value: centimeters, unit: UnitLength.centimeters), format: .measurement(width: .abbreviated, usage: .asProvided))
    }

    private func erase() async {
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
