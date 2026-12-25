import SwiftUI

struct TodayView: View {
    let model: AppModel
    let showTrends: () -> Void
    @State private var sheet: Sheet?
    @State private var pendingDeletion: Reading?
    @State private var deletionFailed = false

    private static let historyLimit = 14

    private enum Sheet: String, Identifiable {
        case manualReading
        case scale
        case height

        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Today")
                .toolbar {
                    if model.state == .ready {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Add a manual reading", systemImage: "plus") { sheet = .manualReading }
                        }
                    }
                }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .manualReading:
                ManualWeightEntryView(
                    save: { entry in
                        try await model.save(entry)
                        self.sheet = nil
                    },
                    cancel: { self.sheet = nil }
                )
            case .scale:
                ScaleWeighInView(
                    save: { measurement in
                        try await model.save(measurement)
                        self.sheet = nil
                    },
                    enterManually: { self.sheet = .manualReading },
                    cancel: { self.sheet = nil }
                )
            case .height:
                HeightEntryView(
                    current: model.heightCentimeters,
                    save: { centimeters in
                        try await model.saveHeight(centimeters)
                        self.sheet = nil
                    },
                    cancel: { self.sheet = nil }
                )
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .loading:
            ProgressView()
        case .unavailable:
            ContentUnavailableView(
                "History unavailable",
                systemImage: "exclamationmark.triangle",
                description: Text("Local storage could not be opened. Existing readings were not changed.")
            )
        case .ready where model.readings.isEmpty:
            ScrollView {
                ContentUnavailableView {
                    Label("No measurements yet", systemImage: "scalemass")
                } description: {
                    Text("Readings stay on this iPhone. No account is needed.")
                } actions: {
                    Button("Weigh with scale") { sheet = .scale }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("weigh-scale")
                    Button("Add a manual reading") { sheet = .manualReading }
                        .buttonStyle(.bordered)
                    Button("Add height (optional)") { sheet = .height }
                }
                .frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.center, for: .alignment)
        case .ready:
            List {
                if let latest = model.readings.first {
                    Section {
                        ReadingRow(reading: latest, previous: model.readings.dropFirst().first, isProminent: true)
                            .deletable { pendingDeletion = latest }
                    } header: {
                        Text("Latest").foregroundStyle(.mutedText)
                    }
                }
                if model.readings.count > 1 {
                    Section {
                        ForEach(model.readings.dropFirst().prefix(Self.historyLimit)) { reading in
                            ReadingRow(reading: reading, previous: nil, isProminent: false)
                                .deletable { pendingDeletion = reading }
                        }
                        Button("See all in Trends", action: showTrends)
                            .accessibilityIdentifier("see-all-trends")
                    } header: {
                        Text("History").foregroundStyle(.mutedText)
                    }
                }
                Section {} footer: { DisclaimerText() }
            }
            .safeAreaInset(edge: .bottom) {
                Button { sheet = .scale } label: {
                    Text("Weigh with scale").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal)
                .padding(.bottom, 8)
                .accessibilityIdentifier("weigh-scale")
            }
            .alert("The reading could not be deleted. Try again.", isPresented: $deletionFailed) {
                Button("OK", role: .cancel) {}
            }
            .confirmationDialog(
                "Delete this reading?",
                isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
                titleVisibility: .visible,
                presenting: pendingDeletion
            ) { reading in
                Button("Delete", role: .destructive) {
                    Task {
                        do { try await model.delete(reading) } catch is CancellationError {} catch { deletionFailed = true }
                    }
                }
            } message: { _ in
                Text("It is removed from this iPhone. Copies in Apple Health or exported files are not affected.")
            }
        }
    }
}

private extension View {
    func deletable(_ action: @escaping () -> Void) -> some View {
        swipeActions { Button("Delete", systemImage: "trash", role: .destructive, action: action) }
            .contextMenu { Button("Delete", systemImage: "trash", role: .destructive, action: action) }
    }
}

private struct ReadingRow: View {
    let reading: Reading
    let previous: Reading?
    let isProminent: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayUnit) private var displayUnit

    private var weight: Measurement<UnitMass> { reading.weight.displayed(in: displayUnit) }

    private var change: Double? {
        previous.map { weight.value - $0.weight.displayed(in: displayUnit).value }
    }

    private func signed(_ width: Measurement<UnitMass>.FormatStyle.UnitWidth, _ value: Double) -> String {
        Measurement(value: value, unit: displayUnit.mass)
            .formatted(.measurement(width: width, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...2)).sign(strategy: .always())))
    }

    @ViewBuilder
    private func changeLabel(_ change: Double) -> some View {
        let rounded = (change * 100).rounded() / 100
        if rounded == 0 {
            Label("No change since previous reading", systemImage: "equal")
        } else {
            Label {
                Text("\(signed(.abbreviated, rounded)) since previous reading")
            } icon: {
                Image(systemName: rounded > 0 ? "arrow.up.right" : "arrow.down.right")
            }
            .accessibilityLabel(Text("\(signed(.wide, rounded)) since previous reading"))
        }
    }

    private var detailLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(weight, format: .reading(.abbreviated))
                .font(isProminent ? .largeTitle.weight(.semibold) : .title3)
                .monospacedDigit()
                .accessibilityLabel(Text(weight, format: .reading(.wide)))
            if isProminent, let change {
                changeLabel(change)
                    .font(.subheadline)
                    .accessibilityIdentifier("reading-change")
            }
            detailLayout {
                Label { Text(reading.origin.label) } icon: { Image(systemName: reading.origin.systemImage) }
                Spacer(minLength: 0)
                Text(reading.capturedAt, format: .dateTime.day().month().year().hour().minute())
            }
            .font(.footnote)
            .foregroundStyle(.mutedText)
        }
        .padding(.vertical, isProminent ? 8 : 2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(isProminent ? "latest-reading" : "history-reading")
    }
}
