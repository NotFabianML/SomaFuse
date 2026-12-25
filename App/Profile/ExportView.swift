import SomaFuseStorage
import SwiftUI

struct ExportView: View {
    let model: AppModel
    let format: ExportFormat
    let done: () -> Void

    @State private var file: URL?
    @State private var failed = false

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
                    } else if failed {
                        Button("Create export") { Task { await create() } }
                    } else {
                        ProgressView("Creating export")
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
            .task { await create() }
            .onDisappear { model.discardExports() }
        }
    }

    private func create() async {
        failed = false
        do {
            file = try await model.export(format)
        } catch {
            failed = true
        }
    }
}
