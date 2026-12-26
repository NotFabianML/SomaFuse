import SomaFuseCore
import SomaFuseHealthContext
import SomaFuseScience
import SomaFuseTrends
import SwiftUI

enum LabMode: String, CaseIterable {
    case summary
    case technical
}

struct LabView: View {
    let model: AppModel
    let showToday: () -> Void
    @State private var editingHeight = false
    @State private var now = Date.now
    @State private var summary = Memo<[LabEntry], LabSummary>()
    @State private var energy = Memo<EnergyInputs, DailyEnergyEstimate?>()
    @State private var fusion = Memo<FusionInputs, FusionMetrics>()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("labMode") private var mode = LabMode.summary

    var body: some View {
        NavigationStack {
            StoreStateView(state: model.state) {
                if model.readings.isEmpty {
                    ContentUnavailableView {
                        Label("No readings yet", systemImage: "scalemass")
                    } description: {
                        Text("Weigh in to see estimates.")
                    } actions: {
                        Button("Go to Today", action: showToday)
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier("lab-go-today")
                    }
                } else {
                    VStack(spacing: 0) {
                        Picker("Lab view", selection: $mode) {
                            Text("Summary").tag(LabMode.summary)
                            Text("Technical").tag(LabMode.technical)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("lab-mode")
                        .padding([.horizontal, .top])
                        if mode == .summary {
                            LabSummaryView(summary: summary.value(for: model.lab) { LabSummary(entries: model.lab) }, energy: dailyEnergy, fusion: fusionMetrics) { editingHeight = true }
                        } else {
                            technicalList
                        }
                    }
                }
            }
            .navigationTitle("Lab")
            .task {
                await model.health.refreshEnergy()
                await model.health.refreshFusionContext()
            }
            .onAppear { now = .now }
            .onChange(of: scenePhase) { if scenePhase == .active { now = .now } }
            .sectionAccent(Accent.lab)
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

    private var dailyEnergy: DailyEnergyEstimate? {
        guard let latest = model.readings.first?.capturedAt, now.timeIntervalSince(latest) <= Self.staleBasalAge else { return nil }
        let inputs = EnergyInputs(
            basalKilocalories: model.lab.first { $0.model == EquationRegistry.cunningham }?.result,
            activeDays: model.health.activeEnergyDays,
            now: now
        )
        return energy.value(for: inputs) {
            DailyEnergyEstimate.make(
                basalKilocalories: inputs.basalKilocalories,
                activeDays: inputs.activeDays,
                now: now,
                calendar: .current
            )
        }
    }

    private var fusionMetrics: FusionMetrics {
        let fatFreeMass = model.lab.first { $0.metric == .fatFreeMass && !$0.isStock && $0.result != nil }
        let inputs = FusionInputs(
            vo2Samples: model.health.vo2MaxSamples,
            weighIn: model.readings.first?.capturedAt,
            weightKilograms: fatFreeMass?.weight?.converted(to: .kilograms).value,
            fatFreeMassKilograms: fatFreeMass?.result,
            fatFreeMassModel: fatFreeMass?.shortName,
            weights: model.readings.map {
                TrendPoint(id: $0.id, date: $0.capturedAt, kilograms: $0.weight.converted(to: .kilograms).value)
            }
        )
        return fusion.value(for: inputs) { FusionMetrics(inputs) }
    }

    private static let staleBasalAge: TimeInterval = 14 * 86_400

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
                        Text(group.title).foregroundStyle(.tint)
                    }
                }
                Section {
                    ForEach(CatalogRow.rows()) { CatalogRowView(row: $0) }
                } header: {
                    Text("Scale outputs").foregroundStyle(.tint)
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("The outputs the scale vendor advertises and what SomaFuse can show for each.")
                        Text("Unverified values come from published equations that are not validated for this foot-to-foot scale. Scale app values reproduce the Mi Fit / Zepp formulas. Both may differ from other apps.")
                        DisclaimerText(text: "Each estimate uses your latest reading and shows its model, version, inputs and sources. Estimates are not diagnoses, and no model is ranked as more accurate.")
                    }
                    .foregroundStyle(.mutedText)
                }
            }
    }
}

private struct EnergyInputs: Equatable {
    let basalKilocalories: Double?
    let activeDays: [DailyValue]
    let now: Date
}

private struct CatalogRowView: View {
    let row: CatalogRow

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(row.id.label).font(.headline)
            switch row.status {
            case .measured:
                Text("Measured by the scale").foregroundStyle(.mutedText)
            case .estimated:
                Text("Research estimate").foregroundStyle(.mutedText)
            case .stockCompatible:
                EvidenceBadge(evidence: .stockCompatible)
            case .unavailable(let reasons):
                ForEach(reasons, id: \.self) { Text($0.explanation).font(.callout).foregroundStyle(.mutedText) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct EvidenceBadge: View {
    let evidence: EvidenceStatus

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: evidence.symbol).foregroundStyle(evidence == .unverified ? .orange : .mutedText)
            Text(evidence.label)
        }
        .font(.caption)
        .foregroundStyle(.mutedText)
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
                    entry.metric.valueText(result, in: displayUnit)
                        .font(.title.weight(.semibold))
                        .monospacedDigit()
                    if let unit = entry.metric.unitLabel(in: displayUnit) {
                        Text(verbatim: unit).foregroundStyle(.mutedText)
                    }
                }
                LabChangeLine(entry)
            } else {
                Text("Unavailable").font(.headline)
                ForEach(entry.restrictions, id: \.self) { restriction in
                    Text(entry.reason(for: restriction)).font(.callout).foregroundStyle(.mutedText)
                }
            }
            Text(verbatim: "\(entry.model.identifier.rawValue) · \(entry.model.version.rawValue)")
                .font(.caption.monospaced())
                .foregroundStyle(.mutedText)
            EvidenceBadge(evidence: entry.evidence)
            if let note = entry.metric.note {
                Text(note).font(.caption).foregroundStyle(.mutedText)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lab-entry-\(entry.model.identifier.rawValue)")
        if offersHeight {
            Button("Add height", action: addHeight)
                .accessibilityIdentifier("lab-add-height")
        }
        if !entry.formula.isEmpty {
            LabeledContent("Equation") { Text(verbatim: entry.formula).font(.callout.monospaced()) }
        }
        if !entry.isStock {
            LabeledContent("Studied in") { Text(LocalizedStringKey(entry.population)) }
        }
        if let error = entry.publishedError {
            LabeledContent("Typical error") { Text(verbatim: error) }
        }
        ForEach(entry.assumptions, id: \.self) { assumption in
            LabeledContent("Assumption") { Text(LocalizedStringKey(assumption)) }
        }
        InputRows(
            weight: entry.weight,
            heightCentimeters: entry.heightCentimeters,
            ageYears: entry.ageYears,
            sex: entry.sex,
            impedanceOhms: entry.impedanceOhms
        )
        if entry.history.count > 1 {
            DisclosureGroup("History") {
                ForEach(entry.history, id: \.self) { HistoryRowView(row: $0, entry: entry) }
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

private struct InputRows: View {
    let weight: Measurement<UnitMass>?
    let heightCentimeters: Double?
    let ageYears: Int?
    let sex: BiologicalSex?
    let impedanceOhms: Double?
    @Environment(\.displayUnit) private var displayUnit

    var body: some View {
        if let weight {
            LabeledContent("Weight input") {
                Text(weight.displayed(in: displayUnit), format: .reading(.abbreviated))
            }
        }
        if let heightCentimeters {
            LabeledContent("Height input") { HeightText(centimeters: heightCentimeters) }
        }
        if let ageYears {
            LabeledContent("Age input") { Text("\(ageYears) years") }
        }
        if let sex {
            LabeledContent("Sex input") { Text(sex == .female ? "Female" : "Male") }
        }
        if let impedanceOhms {
            LabeledContent("Impedance input") { Text(impedanceOhms, format: .number.precision(.fractionLength(0))) + Text(verbatim: " Ω") }
        }
    }
}

private struct HistoryRowView: View {
    let row: LabEntry.HistoryRow
    let entry: LabEntry
    @State private var inspecting = false
    @Environment(\.displayUnit) private var displayUnit

    var body: some View {
        Button { inspecting = true } label: {
            HStack {
                summary
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.mutedText)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("history-row")
        .sheet(isPresented: $inspecting) { HistoryDetailView(row: row, entry: entry) }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                entry.metric.valueText(row.value, in: displayUnit)
                    .font(.headline)
                    .monospacedDigit()
                if let unit = entry.metric.unitLabel(in: displayUnit) {
                    Text(verbatim: unit).foregroundStyle(.mutedText)
                }
            }
            Text(row.date, format: .dateTime.year().month().day().hour().minute())
                .font(.callout)
                .foregroundStyle(.mutedText)
            Text(verbatim: row.version.rawValue)
                .font(.caption.monospaced())
                .foregroundStyle(.mutedText)
            if let height = row.readings.heightCentimeters {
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
    }
}

private struct HistoryDetailView: View {
    let row: LabEntry.HistoryRow
    let entry: LabEntry
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayUnit) private var displayUnit

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent(entry.metric.label) {
                        HStack(spacing: 4) {
                            entry.metric.valueText(row.value, in: displayUnit).monospacedDigit()
                            if let unit = entry.metric.unitLabel(in: displayUnit) {
                                Text(verbatim: unit)
                            }
                        }
                    }
                    if let measuredAt = row.measuredAt {
                        LabeledContent("Measured") { Text(measuredAt, format: .dateTime.year().month().day().hour().minute()) }
                    }
                    LabeledContent("Model") {
                        Text(verbatim: "\(entry.model.identifier.rawValue) · \(row.version.rawValue)").font(.callout.monospaced())
                    }
                    if let evidence = row.evidence {
                        EvidenceBadge(evidence: evidence)
                    }
                }
                Section("Inputs at the time") {
                    InputRows(
                        weight: row.readings.weight,
                        heightCentimeters: row.readings.heightCentimeters,
                        ageYears: row.readings.ageYears,
                        sex: row.readings.sex,
                        impedanceOhms: row.readings.impedanceOhms
                    )
                    if !row.hasRecordedInputs {
                        LabeledContent("Missing inputs") { Text("Not recorded") }
                    }
                    LabeledContent("Observations used") { Text(row.observationCount, format: .number) }
                    if let assumptions = row.assumptions {
                        ForEach(assumptions, id: \.self) { assumption in
                            LabeledContent("Assumption") { Text(LocalizedStringKey(assumption)) }
                        }
                    } else {
                        LabeledContent("Assumption") { Text("Not recorded") }
                    }
                }
            }
            .navigationTitle("Saved estimate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .accessibilityIdentifier("history-detail")
    }
}
