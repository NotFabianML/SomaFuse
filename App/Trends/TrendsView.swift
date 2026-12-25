import Charts
import SomaFuseTrends
import SwiftUI

private enum TrendWindow: Int, CaseIterable, Identifiable {
    case seven = 7
    case fourteen = 14
    case thirty = 30
    case ninety = 90

    var id: Int { rawValue }

    var rolling: RollingMean {
        switch self {
        case .seven: .sevenDay
        case .fourteen: .fourteenDay
        case .thirty: .thirtyDay
        case .ninety: .ninetyDay
        }
    }

    var modelLabel: String { "\(rolling.identifier) v\(rolling.version)" }
}

struct TrendsView: View {
    let model: AppModel
    @AppStorage("trendsWindowDays") private var windowDays = TrendWindow.seven.rawValue

    private var window: TrendWindow {
        TrendWindow(rawValue: windowDays) ?? .seven
    }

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
                            Picker("Average window", selection: $windowDays) {
                                ForEach(TrendWindow.allCases) { option in
                                    Text("\(option.rawValue) d").tag(option.rawValue)
                                }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityIdentifier("window-picker")
                            WeightChart(
                                points: points,
                                rolling: window.rolling.summarize(points),
                                windowDays: window.rawValue,
                                modelLabel: window.modelLabel,
                                unit: displayUnit,
                                flagged: Set(flaggedReadings.map(\.capturedAt))
                            )
                                .frame(minHeight: 240)
                                .accessibilityIdentifier("weight-chart")
                        } footer: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Dots are your saved readings. The dashed line is the average of the last \(window.rawValue) days when at least 3 readings exist. The shaded band is one standard error. Days without readings are left empty.").foregroundStyle(.mutedText)
                                Text(verbatim: window.modelLabel).font(.footnote).foregroundStyle(.mutedText)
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
    let windowDays: Int
    let modelLabel: String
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
                AreaMark(
                    x: .value("Date", point.date),
                    yStart: .value("Lower", value(point.kilograms - point.standardError)),
                    yEnd: .value("Upper", value(point.kilograms + point.standardError))
                )
                .foregroundStyle(Color.primary.opacity(0.12))
                .accessibilityLabel(Text("Standard error band"))
                .accessibilityValue(spoken(point.standardError))
            }
            ForEach(rolling, id: \.self) { point in
                LineMark(x: .value("Date", point.date), y: .value("Average", value(point.kilograms)))
                    .foregroundStyle(Color.primary.opacity(0.7))
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    .accessibilityLabel(Text("\(windowDays)-day average, \(modelLabel)"))
                    .accessibilityValue(spoken(point.kilograms))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel(unit.name(.short, locale: .current))
    }
}
