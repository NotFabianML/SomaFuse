import SwiftUI

struct ReadingDetailView: View {
    let model: AppModel
    let reading: Reading
    @State private var memo = Memo<ReadingContextInputs, ReadingContext>()

    private var previous: Reading? {
        model.readings.drop { $0.id != reading.id }.dropFirst().first
    }

    private var context: ReadingContext {
        memo.value(for: ReadingContextInputs(reading: reading, health: model.health)) {
            ReadingContext(ReadingContextInputs(reading: reading, health: model.health))
        }
    }

    var body: some View {
        let context = context
        List {
            Section {
                ReadingRow(reading: reading, previous: previous, isProminent: true)
            }
            if !model.health.isConnected {
                Section {
                    Text("Connect Apple Health in Profile to see context from your Apple Watch.")
                        .foregroundStyle(.mutedText)
                        .accessibilityIdentifier("context-unavailable")
                }
            } else if !context.isEmpty {
                Section {
                    if let sleep = context.sleep {
                        row("fusion.context.sleep", value: Text(Duration.seconds(sleep).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))), spoken: Text(Duration.seconds(sleep).formatted(.units(allowed: [.hours, .minutes], width: .wide))), id: "context-sleep")
                    }
                    if let hrv = context.hrv {
                        row("fusion.context.hrv", value: Text("\(hrv, format: .number.precision(.fractionLength(0))) ms"), id: "context-hrv")
                    }
                    if let bpm = context.restingHeartRate {
                        row("fusion.context.restingHR", value: Text("\(bpm, format: .number.precision(.fractionLength(0))) bpm"), id: "context-resting-hr")
                    }
                    if let deviation = context.temperatureDeviation {
                        row("fusion.context.wristTemp", value: Text(Self.temperature(deviation)), id: "context-wrist-temperature")
                    }
                } header: {
                    Text("fusion.context.title")
                } footer: {
                    Text("fusion.context.caveat")
                }
            }
        }
        .navigationTitle("Reading")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("reading-detail")
        .task {
            await model.health.refreshRestingHeartRate()
            await model.health.refreshFusionContext()
        }
    }

    private func row(_ title: LocalizedStringKey, value: Text, spoken: Text? = nil, id: String) -> some View {
        LabeledContent {
            value.monospacedDigit().accessibilityLabel(spoken ?? value)
        } label: {
            Text(title)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    private static func temperature(_ celsius: Double) -> String {
        let usesFahrenheit = Locale.current.measurementSystem == .us
        let rounded = ((usesFahrenheit ? celsius * 9 / 5 : celsius) * 10).rounded() / 10
        let number = rounded == 0
            ? 0.0.formatted(.number.precision(.fractionLength(1)))
            : rounded.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always()))
        return "\(number) \(usesFahrenheit ? "°F" : "°C")"
    }
}

struct ReadingContextStrip: View {
    let reading: Reading
    let health: HealthConnection
    @State private var memo = Memo<ReadingContextInputs, ReadingContext>()

    var body: some View {
        let inputs = ReadingContextInputs(reading: reading, health: health)
        let context = memo.value(for: inputs) { ReadingContext(inputs) }
        if !context.isEmpty {
            parts(context)
                .font(.footnote)
                .foregroundStyle(.mutedText)
                .accessibilityIdentifier("context-strip")
        }
    }

    private func parts(_ context: ReadingContext) -> Text {
        var items: [Text] = []
        if let sleep = context.sleep {
            items.append(Text("\(Image(systemName: "bed.double")) \(Duration.seconds(sleep).formatted(.units(allowed: [.hours, .minutes], width: .narrow)))"))
        }
        if let hrv = context.hrv {
            items.append(Text("\(Image(systemName: "waveform.path.ecg")) \(hrv, format: .number.precision(.fractionLength(0))) ms"))
        }
        if let bpm = context.restingHeartRate {
            items.append(Text("\(Image(systemName: "heart")) \(bpm, format: .number.precision(.fractionLength(0))) bpm"))
        }
        let separator = Text(" · ")
        return items.dropFirst().reduce(items[0]) { $0 + separator + $1 }
    }
}
