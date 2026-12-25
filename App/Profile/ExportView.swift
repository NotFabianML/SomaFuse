import SomaFuseStorage
import SwiftUI

struct ExportView: View {
    let model: AppModel
    let format: ExportFormat
    let done: () -> Void

    @State private var file: URL?
    @State private var isExporting = false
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
                Section("Included fields") {
                    ForEach(fields, id: \.self) { Text(verbatim: $0).font(.body.monospaced()) }
                }
                Section {
                    Label("Anyone with this file can read your readings. SomaFuse cannot protect or delete copies you share.", systemImage: "exclamationmark.shield")
                }
                Section {
                    if let file {
                        ShareLink(item: file) { Label("Share export", systemImage: "square.and.arrow.up") }
                    } else {
                        Button("Create export") { Task { await create() } }
                            .disabled(isExporting)
                    }
                } footer: {
                    if failed {
                        Text("The export could not be created. Try again.").foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(format == .json ? "JSON export" : "CSV export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", action: done) }
            }
            .onDisappear { model.discardExports() }
        }
    }

    private func create() async {
        isExporting = true
        defer { isExporting = false }
        do {
            file = try await model.export(format)
            failed = false
        } catch {
            failed = true
        }
    }
}
