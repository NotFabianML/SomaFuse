import SwiftUI

struct TodayView: View {
    let model: AppModel
    @State private var sheet: Sheet?
    @State private var pendingDeletion: Reading?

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
                        ToolbarItemGroup(placement: .primaryAction) {
                            Button("Weigh with scale", systemImage: "scalemass") { sheet = .scale }
                                .accessibilityIdentifier("weigh-scale")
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
                        ReadingRow(reading: latest, isProminent: true)
                            .deletable { pendingDeletion = latest }
                    } header: {
                        Text("Latest").foregroundStyle(.mutedText)
                    }
                }
                if model.readings.count > 1 {
                    Section {
                        ForEach(model.readings.dropFirst()) { reading in
                            ReadingRow(reading: reading, isProminent: false)
                                .deletable { pendingDeletion = reading }
                        }
                    } header: {
                        Text("History").foregroundStyle(.mutedText)
                    }
                }
                Section {} footer: { DisclaimerText() }
            }
            .confirmationDialog(
                "Delete this reading?",
                isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
                titleVisibility: .visible,
                presenting: pendingDeletion
            ) { reading in
                Button("Delete", role: .destructive) { Task { try? await model.delete(reading) } }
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
    let isProminent: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var detailLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(reading.weight, format: .reading(.abbreviated))
                .font(isProminent ? .largeTitle.weight(.semibold) : .title3)
                .monospacedDigit()
                .accessibilityLabel(Text(reading.weight, format: .reading(.wide)))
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
