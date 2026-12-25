import Charts
import SomaFuseTrends
import SwiftUI

struct TrendsView: View {
    let model: AppModel

    private var displayUnit: UnitMass {
        model.readings.first?.weight.unit ?? .kilograms
    }

    private var flaggedReadings: [Reading] {
        model.readings.filter { model.health.workoutFlags.contains($0.id) }
    }

    private var refreshKey: FlagRefresh {
        FlagRefresh(ids: model.readings.map(\.id), connected: model.health.isConnected)
    }

    private var points: [TrendPoint] {
        model.readings.map { TrendPoint(date: $0.capturedAt, kilograms: $0.weight.converted(to: .kilograms).value) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if model.readings.isEmpty {
                    ContentUnavailableView(
                        "No trend yet",
                        systemImage: "chart.xyaxis.line",
                        description: Text("Add readings to see them over time.")
                    )
                } else {
                    List {
                        Section {
                            WeightChart(
                                points: points,
                                rolling: RollingMean.sevenDay.summarize(points),
                                unit: displayUnit,
                                flagged: Set(flaggedReadings.map(\.capturedAt))
                            )
                                .frame(minHeight: 240)
                                .accessibilityIdentifier("weight-chart")
                        } footer: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Dots are your saved readings. The dashed line is the average of the last 7 days when at least 3 readings exist. Days without readings are left empty.").foregroundStyle(.mutedText)
                                DisclaimerText()
                            }
                        }
                        if !flaggedReadings.isEmpty {
                            Section {
                                ForEach(flaggedReadings) { reading in
                                    WorkoutFlagRow(reading: reading)
                                }
                            } header: {
                                Text("Readings after a workout").foregroundStyle(.mutedText)
                            } footer: {
                                Text("These readings were taken within 24 hours after a workout in Apple Health. Their values are unchanged.").foregroundStyle(.mutedText)
                            }
                        }
                    }
                }
            }
            .task(id: refreshKey) {
                await model.health.refreshFlags(for: model.readings.map { ($0.id, $0.capturedAt) })
            }
            .navigationTitle("Trends")
        }
    }
}

private struct FlagRefresh: Hashable {
    let ids: [UUID]
    let connected: Bool
}

private struct WorkoutFlagRow: View {
    let reading: Reading
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout())
    }

    var body: some View {
        layout {
            Text(reading.capturedAt, format: .dateTime.day().month().year().hour().minute())
            Spacer(minLength: 8)
            Text(reading.weight, format: .reading(.abbreviated)).monospacedDigit()
            Label("Workout earlier", systemImage: "figure.run")
                .font(.footnote)
                .foregroundStyle(.mutedText)
                .padding(.leading, 8)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("workout-flag")
    }
}

private struct WeightChart: View {
    let points: [TrendPoint]
    let rolling: [RollingPoint]
    let unit: UnitMass
    let flagged: Set<Date>

    private func value(_ kilograms: Double) -> Double {
        Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unit).value
    }

    private func spoken(_ kilograms: Double) -> String {
        Measurement(value: value(kilograms), unit: unit).formatted(.reading(.wide))
    }

    var body: some View {
        Chart {
            ForEach(points, id: \.self) { point in
                let isFlagged = flagged.contains(point.date)
                PointMark(x: .value("Date", point.date), y: .value("Weight", value(point.kilograms)))
                    .foregroundStyle(isFlagged ? Color.accentColor : Color.body)
                    .symbol(isFlagged ? BasicChartSymbolShape.diamond : .circle)
                    .accessibilityLabel(Text(point.date, format: .dateTime.day().month().year()))
                    .accessibilityValue(Text(verbatim: isFlagged ? spoken(point.kilograms) + ", " + String(localized: "Workout earlier") : spoken(point.kilograms)))
            }
            ForEach(rolling, id: \.self) { point in
                LineMark(x: .value("Date", point.date), y: .value("7-day average", value(point.kilograms)))
                    .foregroundStyle(Color.primary.opacity(0.7))
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    .accessibilityLabel(Text("7-day average"))
                    .accessibilityValue(spoken(point.kilograms))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel(unit.name(.short, locale: .current))
    }
}
