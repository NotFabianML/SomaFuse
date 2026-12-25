import SwiftUI

struct TodayView: View {
    let model: TodayModel
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case manualReading
        case height

        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Today")
                .toolbar {
                    if model.state == .ready {
                        ToolbarItem(placement: .primaryAction) { addMenu }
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
                    Button("Add a manual reading") { sheet = .manualReading }
                        .buttonStyle(.borderedProminent)
                    Button("Add height (optional)") { sheet = .height }
                }
                .frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.center, for: .alignment)
        case .ready:
            List {
                if let latest = model.readings.first {
                    Section("Latest") {
                        ReadingRow(reading: latest, isProminent: true)
                    }
                }
                if model.readings.count > 1 {
                    Section("History") {
                        ForEach(model.readings.dropFirst()) { ReadingRow(reading: $0, isProminent: false) }
                    }
                }
            }
        }
    }

    private var addMenu: some View {
        Menu {
            Button("Add a manual reading", systemImage: "square.and.pencil") { sheet = .manualReading }
            Button(model.heightCentimeters == nil ? "Add height (optional)" : "Edit height", systemImage: "ruler") { sheet = .height }
        } label: {
            Label("Add", systemImage: "plus")
        }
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
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, isProminent ? 8 : 2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(isProminent ? "latest-reading" : "history-reading")
    }
}
