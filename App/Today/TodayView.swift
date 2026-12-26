import SwiftUI

struct TodayView: View {
    let model: AppModel
    @State private var sheet: Sheet?
    @State private var manualSaves = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let historyLimit = 14

    private enum Sheet: String, Identifiable {
        case manualReading
        case scale
        case height
        case profileSetup

        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Today")
                .sectionAccent(Accent.today)
                .toolbar {
                    if model.state == .ready {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Add a manual reading", systemImage: "plus") { sheet = .manualReading }
                        }
                    }
                }
        }
        .sensoryFeedback(.success, trigger: manualSaves)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .manualReading:
                ManualWeightEntryView(
                    save: { entry in
                        try await model.save(entry)
                        manualSaves += 1
                        self.sheet = nil
                    },
                    cancel: { self.sheet = nil }
                )
            case .scale:
                ScaleWeighInView(
                    save: { measurement in try await model.save(measurement) },
                    enterManually: { self.sheet = .manualReading },
                    cancel: { self.sheet = nil }
                )
            case .profileSetup:
                ProfileSetupSheet(model: model) { self.sheet = nil }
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
                if model.showsProfileSetup, !dynamicTypeSize.isAccessibilitySize {
                    setupCard
                }
                ContentUnavailableView {
                    Label("No measurements yet", systemImage: "scalemass")
                } description: {
                    Text("Readings stay on this iPhone. No account is needed.")
                } actions: {
                    Button { sheet = .scale } label: { Text("Weigh with scale").foregroundStyle(.onBody) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("weigh-scale")
                    Button("Add a manual reading") { sheet = .manualReading }
                        .buttonStyle(.bordered)
                    if !model.showsProfileSetup, model.heightCentimeters == nil {
                        Button("Add height (optional)") { sheet = .height }
                    }
                }
                .frame(maxWidth: .infinity)
                if model.showsProfileSetup, dynamicTypeSize.isAccessibilitySize {
                    setupCard
                }
            }
            .defaultScrollAnchor(.center, for: .alignment)
            .settling(value: model.showsProfileSetup)
        case .ready:
            List {
                if model.showsProfileSetup {
                    Section { ProfileSetupCard(model: model) { sheet = .profileSetup } }
                }
                if let latest = model.readings.first {
                    Section {
                        NavigationLink {
                            ReadingDetailView(model: model, reading: latest)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                ReadingRow(reading: latest, previous: model.readings.dropFirst().first, isProminent: true)
                                ReadingContextStrip(reading: latest, health: model.health)
                            }
                        }
                        .accessibilityIdentifier("latest-reading")
                        .deletable { try await model.delete(latest) }
                    } header: {
                        Text("Latest").foregroundStyle(.tint)
                    }
                }
                if model.readings.count > 1 {
                    Section {
                        ForEach(model.readings.dropFirst().prefix(Self.historyLimit)) { reading in
                            NavigationLink {
                                ReadingDetailView(model: model, reading: reading)
                            } label: {
                                ReadingRow(reading: reading, previous: nil, isProminent: false)
                            }
                            .accessibilityIdentifier("history-reading")
                            .deletable { try await model.delete(reading) }
                        }
                        NavigationLink("All readings") { AllReadingsView(model: model) }
                            .accessibilityIdentifier("all-readings")
                    } header: {
                        Text("History").foregroundStyle(.tint)
                    }
                }
                Section {} footer: { DisclaimerText() }
            }
            .contentMargins(.bottom, 72, for: .scrollContent)
            .settling(value: model.showsProfileSetup)
            .settling(value: ReadingsKey(count: model.readings.count, firstID: model.readings.first?.id))
            .safeAreaInset(edge: .bottom) { weighButton }
        }
    }

    private var setupCard: some View {
        ProfileSetupCard(model: model) { sheet = .profileSetup }
            .padding()
            .background(.background.secondary, in: .rect(cornerRadius: 12))
            .padding()
    }

    private var weighButton: some View {
        Button { sheet = .scale } label: {
            Label("Weigh with scale", systemImage: "scalemass")
                .labelStyle(WeighLabelStyle(compact: dynamicTypeSize.isAccessibilitySize))
                .foregroundStyle(.onBody)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .frame(maxWidth: .infinity, alignment: dynamicTypeSize.isAccessibilitySize ? .trailing : .center)
        .padding(.horizontal)
        .padding(.bottom, 8)
        .accessibilityLabel("Weigh with scale")
        .accessibilityIdentifier("weigh-scale")
    }
}

private struct WeighLabelStyle: LabelStyle {
    let compact: Bool

    func makeBody(configuration: Configuration) -> some View {
        if compact {
            configuration.icon
        } else {
            configuration.title.frame(maxWidth: .infinity)
        }
    }
}

private struct ReadingsKey: Equatable {
    let count: Int
    let firstID: UUID?
}
