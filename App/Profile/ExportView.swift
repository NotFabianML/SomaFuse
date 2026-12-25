import SomaFuseStorage
import SwiftUI

struct ExportView: View {
    let model: AppModel
    let format: ExportFormat
    let done: () -> Void

    @State private var file: URL?
    @State private var failed = false
    @State private var isCreating = false
    @State private var attempt = 0

    private var fields: [String] {
        switch format {
        case .json: ["schemaVersion", "sessions", "observations"]
        case .csv: ["session_id", "captured_at", "metric", "value", "value_lower", "value_upper", "unit", "origin", "source", "model_version", "unavailable_reason"]
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Anyone with this file can read your readings. SomaFuse cannot protect or delete copies you share.", systemImage: "exclamationmark.shield")
                }
                Section {
                    DisclosureGroup("Included fields") {
                        ForEach(fields, id: \.self) { Text(verbatim: $0).font(.body.monospaced()) }
                    }
                }
                Section {
                    if let file {
                        ShareLink(item: file) { Label("Share export", systemImage: "square.and.arrow.up") }
                    } else if isCreating {
                        ProgressView("Creating export")
                    } else {
                        Button("Create export") { attempt += 1 }
                            .accessibilityIdentifier("export-create")
                    }
                } footer: {
                    if failed {
                        ErrorLabel(message: "The export could not be created. Try again.")
                    }
                }
            }
            .navigationTitle(format == .json ? "JSON export" : "CSV export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", action: done) }
            }
            .task(id: attempt) { await create() }
            .onDisappear { model.discardExports() }
        }
    }

    private func create() async {
        guard attempt > 0 else { return }
        failed = false
        isCreating = true
        defer { isCreating = false }
        do {
            let created = try await model.export(format)
            if Task.isCancelled { model.discardExports() } else { file = created }
        } catch {
            if Task.isCancelled { model.discardExports() } else { failed = true }
        }
    }
}
