import SomaFuseCore
import SwiftUI

enum LabMode: String, CaseIterable {
    case summary
    case technical
}

struct LabView: View {
    let model: AppModel
    @State private var editingHeight = false
    @AppStorage("labMode") private var mode = LabMode.summary

    var body: some View {
        NavigationStack {
            StoreStateView(state: model.state) {
                VStack(spacing: 0) {
                    Picker("Lab view", selection: $mode) {
                        Text("Summary").tag(LabMode.summary)
                        Text("Technical").tag(LabMode.technical)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("lab-mode")
                    .padding([.horizontal, .top])
                    if mode == .summary {
                        LabSummaryView(summary: LabSummary(entries: model.lab))
                    } else {
                        technicalList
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

    private var technicalList: some View {
            List {
                let heightPromptID = model.lab.first { $0.restrictions.contains(where: \.needsHeight) }?.id
                ForEach(LabGroup.allCases, id: \.self) { group in
                    let entries = model.lab.filter { group.contains($0.metric) }
                    Section {
                        ForEach(entries) { entry in
                            LabEntryView(entry: entry, offersHeight: entry.id == heightPromptID) { editingHeight = true }
                        }
                    } header: {
                        Text(group.title).foregroundStyle(.mutedText)
                    }
                }
                Section {
                    ForEach(CatalogRow.rows()) { CatalogRowView(row: $0) }
                } header: {
                    Text("Scale outputs").foregroundStyle(.mutedText)
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("The outputs the scale vendor advertises and what SomaFuse can show for each.")
                        Text("Unverified values come from published equations that are not validated for this foot-to-foot scale. They may differ from other apps.")
                        DisclaimerText(text: "Each estimate uses your latest reading and shows its model, version, inputs and sources. Estimates are not diagnoses, and no model is ranked as more accurate.")
                    }
                    .foregroundStyle(.mutedText)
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

struct LabEntryView: View {
    let entry: LabEntry
    let offersHeight: Bool
    let addHeight: () -> Void
    @Environment(\.displayUnit) private var displayUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.metric.label).font(.subheadline).foregroundStyle(.mutedText)
            if let result = entry.result {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(result, format: .number.precision(.fractionLength(entry.metric.fractionDigits)))
                        .font(.title.weight(.semibold))
                        .monospacedDigit()
                    Text(entry.metric.unit).foregroundStyle(.mutedText)
                }
            } else {
                Text("Unavailable").font(.headline)
            }
            Text(verbatim: "\(entry.model.identifier.rawValue) · \(entry.model.version.rawValue)")
                .font(.caption.monospaced())
                .foregroundStyle(.mutedText)
            if entry.isVerified {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal")
                    Text("Verified formula")
                }
                .font(.caption)
                .foregroundStyle(.mutedText)
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "flask").foregroundStyle(.orange)
                    Text("Unverified research estimate")
                }
                .font(.caption)
                .foregroundStyle(.mutedText)
            }
            if let note = entry.metric.note {
                Text(note).font(.caption).foregroundStyle(.mutedText)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lab-entry-\(entry.model.identifier.rawValue)")
        ForEach(entry.restrictions, id: \.self) { restriction in
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Image(systemName: "info.circle")
                Text(entry.reason(for: restriction))
            }
            .font(.callout)
            .accessibilityElement(children: .combine)
        }
        if offersHeight {
            Button("Add height", action: addHeight)
                .accessibilityIdentifier("lab-add-height")
        }
        if !entry.formula.isEmpty {
            LabeledContent("Equation") { Text(verbatim: entry.formula).font(.callout.monospaced()) }
        }
        LabeledContent("Studied in") { Text(verbatim: entry.population) }
        if let error = entry.publishedError {
            LabeledContent("Typical error") { Text(verbatim: error) }
        }
        ForEach(entry.assumptions, id: \.self) { assumption in
            LabeledContent("Assumption") { Text(LocalizedStringKey(assumption)) }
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
        if let age = entry.ageYears {
            LabeledContent("Age input") { Text("\(age) years") }
        }
        if let sex = entry.sex {
            LabeledContent("Sex input") { Text(sex == .female ? "Female" : "Male") }
        }
        if let ohms = entry.impedanceOhms {
            LabeledContent("Impedance input") { Text(ohms, format: .number.precision(.fractionLength(0))) + Text(verbatim: " Ω") }
        }
        if entry.history.count > 1 {
            DisclosureGroup("History") {
                ForEach(entry.history, id: \.self) { HistoryRowView(row: $0, metric: entry.metric) }
            }
        }
        ForEach(entry.citations, id: \.url) { citation in
            Link(destination: citation.url) {
                Label { Text(verbatim: citation.title) } icon: { Image(systemName: "book") }
            }
            .font(.callout)
        }
    }
}

private struct HistoryRowView: View {
    let row: LabEntry.HistoryRow
    let metric: Metric

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(row.value, format: .number.precision(.fractionLength(metric.fractionDigits)))
                    .font(.headline)
                    .monospacedDigit()
                Text(metric.unit).foregroundStyle(.mutedText)
            }
            if let date = row.date {
                Text(date, format: .dateTime.year().month().day().hour().minute())
                    .font(.callout)
                    .foregroundStyle(.mutedText)
            }
            Text(verbatim: row.version.rawValue)
                .font(.caption.monospaced())
                .foregroundStyle(.mutedText)
            if let height = row.heightCentimeters {
                LabeledContent("Height input") { HeightText(centimeters: height) }
                    .font(.callout)
            }
            if row.modelChanged {
                Label("Model changed", systemImage: "arrow.triangle.2.circlepath").font(.caption)
            }
            if row.profileChanged {
                Label("Profile changed", systemImage: "person.crop.circle.badge.checkmark").font(.caption)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("history-row")
    }
}
