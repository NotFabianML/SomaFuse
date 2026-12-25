import SwiftUI

struct LabView: View {
    let model: AppModel

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Each estimate uses your latest reading and shows its model, version, inputs and sources. Estimates are not diagnoses, and no model is ranked as more accurate.")
                        .font(.callout)
                        .foregroundStyle(.mutedText)
                }
                ForEach(model.lab) { entry in
                    Section {
                        LabEntryView(entry: entry)
                    } header: {
                        Text(entry.metric.label).foregroundStyle(.mutedText)
                    }
                }
                Section {
                    ForEach(CatalogRow.rows()) { CatalogRowView(row: $0) }
                } header: {
                    Text("Scale outputs").foregroundStyle(.mutedText)
                } footer: {
                    Text("The 13 outputs the scale vendor advertises and what SomaFuse can show for each.").foregroundStyle(.mutedText)
                }
            }
            .navigationTitle("Lab")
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

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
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
            Text(entry.isVerified ? "Verified formula" : "Unverified research model")
                .font(.caption)
                .foregroundStyle(.mutedText)
        }
        .accessibilityElement(children: .combine)
        ForEach(entry.restrictions, id: \.self) { restriction in
            Label { Text(restriction.explanation) } icon: { Image(systemName: "info.circle") }
                .font(.callout)
        }
        if let weight = entry.weight {
            LabeledContent("Weight input") {
                Text(weight, format: .reading(.abbreviated))
            }
        }
        if let height = entry.heightCentimeters {
            LabeledContent("Height input") {
                Text(Measurement(value: height, unit: UnitLength.centimeters), format: .measurement(width: .abbreviated, usage: .asProvided))
            }
        }
        ForEach(entry.earlier, id: \.self) { result in
            LabeledContent {
                Text(result.value, format: .number.precision(.fractionLength(1)))
                    .monospacedDigit()
            } label: {
                Text("Earlier result")
                if let height = result.heightCentimeters {
                    Text(Measurement(value: height, unit: UnitLength.centimeters), format: .measurement(width: .abbreviated, usage: .asProvided))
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
