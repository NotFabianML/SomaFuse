import SwiftUI

struct LabView: View {
    let model: AppModel
    @State private var editingHeight = false

    var body: some View {
        NavigationStack {
            StoreStateView(state: model.state) {
                List {
                    let heightPromptID = model.lab.first { $0.restrictions.contains(where: \.needsHeight) }?.id
                    ForEach(model.lab) { entry in
                        Section {
                            LabEntryView(entry: entry, offersHeight: entry.id == heightPromptID) { editingHeight = true }
                        } header: {
                            Text(verbatim: entry.model.identifier.rawValue).foregroundStyle(.mutedText)
                        }
                    }
                    Section {
                        ForEach(CatalogRow.rows()) { CatalogRowView(row: $0) }
                    } header: {
                        Text("Scale outputs").foregroundStyle(.mutedText)
                    } footer: {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("The outputs the scale vendor advertises and what SomaFuse can show for each.")
                            DisclaimerText(text: "Each estimate uses your latest reading and shows its model, version, inputs and sources. Estimates are not diagnoses, and no model is ranked as more accurate.")
                        }
                        .foregroundStyle(.mutedText)
                    }
                }
            }
            .navigationTitle("Lab")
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
        }
    }
}

private struct CatalogRowView: View {
    let row: CatalogRow

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(row.id.label).font(.headline)
            switch row.status {
            case .measured:
                Text("Measured by the scale").foregroundStyle(.mutedText)
            case .estimated(let model):
                Text(verbatim: "\(model.identifier.rawValue) · \(model.version.rawValue)")
                    .font(.callout.monospaced())
                    .foregroundStyle(.mutedText)
            case .unavailable(let reasons):
                ForEach(reasons, id: \.self) { Text($0.explanation).font(.callout).foregroundStyle(.mutedText) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct LabEntryView: View {
    let entry: LabEntry
    let offersHeight: Bool
    let addHeight: () -> Void
    @Environment(\.displayUnit) private var displayUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.metric.label).font(.subheadline).foregroundStyle(.mutedText)
            if let result = entry.result {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(result, format: .number.precision(.fractionLength(1)))
                        .font(.title.weight(.semibold))
                        .monospacedDigit()
                    Text(verbatim: "kg/m²").foregroundStyle(.mutedText)
                }
            } else {
                Text("Unavailable").font(.headline)
            }
            Text(verbatim: "\(entry.model.identifier.rawValue) · \(entry.model.version.rawValue)")
                .font(.caption.monospaced())
                .foregroundStyle(.mutedText)
            if entry.isVerified {
                Label("Verified formula", systemImage: "checkmark.seal")
                    .font(.caption)
                    .foregroundStyle(.mutedText)
            } else {
                Label { Text("Unverified research model") } icon: { Image(systemName: "flask").foregroundStyle(.orange) }
                    .font(.caption)
                    .foregroundStyle(.mutedText)
            }
        }
        .accessibilityElement(children: .combine)
        ForEach(entry.restrictions, id: \.self) { restriction in
            Label { Text(restriction.explanation) } icon: { Image(systemName: "info.circle") }
                .font(.callout)
        }
        if offersHeight {
            Button("Add height", action: addHeight)
                .accessibilityIdentifier("lab-add-height")
        }
        if let weight = entry.weight {
            LabeledContent("Weight input") {
                Text(weight.displayed(in: displayUnit), format: .reading(.abbreviated))
            }
        }
        if let height = entry.heightCentimeters {
            LabeledContent("Height input") {
                HeightText(centimeters: height)
            }
        }
        ForEach(entry.earlier, id: \.self) { result in
            LabeledContent {
                Text(result.value, format: .number.precision(.fractionLength(1)))
                    .monospacedDigit()
            } label: {
                Text("Earlier result")
                if let height = result.heightCentimeters {
                    HeightText(centimeters: height)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("earlier-result")
        }
        ForEach(entry.citations, id: \.url) { citation in
            Link(destination: citation.url) {
                Label { Text(verbatim: citation.title) } icon: { Image(systemName: "book") }
            }
            .font(.callout)
        }
    }
}
