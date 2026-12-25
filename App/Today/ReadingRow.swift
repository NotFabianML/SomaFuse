import SwiftUI

extension View {
    func deletable(_ action: @escaping () -> Void) -> some View {
        swipeActions { Button("Delete", systemImage: "trash", role: .destructive, action: action) }
            .contextMenu { Button("Delete", systemImage: "trash", role: .destructive, action: action) }
    }
}

struct ReadingRow: View {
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

extension View {
    func deletingReadings(model: AppModel, pending: Binding<Reading?>) -> some View {
        modifier(ReadingDeletion(model: model, pending: pending))
    }
}

private struct ReadingDeletion: ViewModifier {
    let model: AppModel
    @Binding var pending: Reading?
    @State private var failed = false

    func body(content: Content) -> some View {
        content
            .alert("The reading could not be deleted. Try again.", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            }
            .confirmationDialog(
                "Delete this reading?",
                isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                titleVisibility: .visible,
                presenting: pending
            ) { reading in
                Button("Delete", role: .destructive) {
                    Task {
                        do { try await model.delete(reading) } catch is CancellationError {} catch { failed = true }
                    }
                }
            } message: { _ in
                Text("It is removed from this iPhone. Copies in Apple Health or exported files are not affected.")
            }
    }
}

struct AllReadingsView: View {
    let model: AppModel
    @State private var pendingDeletion: Reading?

    var body: some View {
        List(model.readings) { reading in
            ReadingRow(reading: reading, previous: nil, isProminent: false)
                .deletable { pendingDeletion = reading }
        }
        .navigationTitle("All readings")
        .navigationBarTitleDisplayMode(.inline)
        .deletingReadings(model: model, pending: $pendingDeletion)
    }
}
