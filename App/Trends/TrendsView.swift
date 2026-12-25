import Charts
import SomaFuseTrends
import SwiftUI

private enum TrendRange: String, CaseIterable, Identifiable {
    case month
    case quarter
    case year
    case all

    var id: String { rawValue }

    var label: LocalizedStringKey {
        switch self {
        case .month: "1M"
        case .quarter: "3M"
        case .year: "1Y"
        case .all: "All"
        }
    }

    private var days: Int? {
        switch self {
        case .month: 30
        case .quarter: 90
        case .year: 365
        case .all: nil
        }
    }

    func start(now: Date, earliest: Date) -> Date {
        days.flatMap { Calendar.current.date(byAdding: .day, value: -$0, to: now) } ?? earliest
    }
}

private extension Color {
    static let activity = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xFF / 255, green: 0x9B / 255, blue: 0x63 / 255, alpha: 1)
            : UIColor(red: 0xA3 / 255, green: 0x42 / 255, blue: 0x14 / 255, alpha: 1)
    })
}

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
    @AppStorage("trendsRange") private var rangeID = TrendRange.quarter.rawValue

    private var window: TrendWindow {
        TrendWindow(rawValue: windowDays) ?? .seven
    }

    private var range: TrendRange {
        TrendRange(rawValue: rangeID) ?? .quarter
    }

    @Environment(\.displayUnit) private var displayUnit
    @Environment(\.scenePhase) private var scenePhase
    @State private var now = Date.now

    private var flaggedReadings: [Reading] {
        model.readings.filter { model.health.workoutFlags.contains($0.id) }
    }

    private var refreshKey: FlagRefresh {
        FlagRefresh(ids: model.readings.map(\.id), connected: model.health.isConnected)
    }

    private var points: [TrendPoint] {
        model.readings
            .map { TrendPoint(id: $0.id, date: $0.capturedAt, kilograms: $0.weight.converted(to: .kilograms).value) }
            .sorted { $0.date < $1.date }
    }

    var body: some View {
        NavigationStack {
            content
                .task(id: refreshKey) {
                    await model.health.refreshFlags(for: model.readings.map { ($0.id, $0.capturedAt) })
                }
                .navigationTitle("Trends")
                .onAppear { now = .now }
                .onChange(of: scenePhase) { if scenePhase == .active { now = .now } }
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
            ContentUnavailableView(
                "No trend yet",
                systemImage: "chart.xyaxis.line",
                description: Text("Add readings to see them over time.")
            )
        case .ready:
            trends
        }
    }

    private var trends: some View {
        let allPoints = points
        let start = range.start(now: now, earliest: allPoints.first?.date ?? now)
        let flaggedInRange = flaggedReadings.filter { $0.capturedAt >= start }
        return List {
            Section {
                Picker("Date range", selection: $rangeID) {
                    ForEach(TrendRange.allCases) { option in
                        Text(option.label).tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("range-picker")
                Picker("Average window", selection: $windowDays) {
                    ForEach(TrendWindow.allCases) { option in
                        Text("\(option.rawValue) d").tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("window-picker")
                WeightChart(
                    points: allPoints.filter { $0.date >= start },
                    rolling: window.rolling.summarize(allPoints).filter { $0.date >= start },
                    domain: start...max(now, start.addingTimeInterval(86_400)),
                    windowDays: window.rawValue,
                    modelLabel: window.modelLabel,
                    unit: displayUnit.mass,
                    flagged: Set(flaggedInRange.map(\.id))
                )
                .frame(minHeight: 240)
                .accessibilityIdentifier("weight-chart")
                ChartLegend()
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("The dashed line is the average of the last \(window.rawValue) days, shown from 3 readings. The shaded band is one standard error.").foregroundStyle(.mutedText)
                    Text(verbatim: window.modelLabel).font(.footnote).foregroundStyle(.mutedText)
                    DisclaimerText()
                }
            }
            if model.bmiEstimates.count >= 2 {
                Section {
                    BMIChart(estimates: model.bmiEstimates)
                        .frame(minHeight: 200)
                        .accessibilityIdentifier("bmi-chart")
                } header: {
                    Text("Body mass index").foregroundStyle(.mutedText)
                } footer: {
                    Text("Each model version is drawn as its own line. A vertical line marks where the model changed.").foregroundStyle(.mutedText)
                }
            }
            if !flaggedInRange.isEmpty {
                Section {
                    ForEach(flaggedInRange) { reading in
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

private struct ChartLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            entry("Reading", systemImage: "circle.fill", color: .body)
            entry("Workout earlier", systemImage: "circle", color: .activity)
            entry("Average", systemImage: "ellipsis", color: .primary)
        }
        .font(.footnote)
    }

    private func entry(_ title: LocalizedStringKey, systemImage: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage).foregroundStyle(color)
            Text(title).foregroundStyle(.mutedText)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct FlagRefresh: Hashable {
    let ids: [UUID]
    let connected: Bool
}

private struct WorkoutFlagRow: View {
    let reading: Reading
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayUnit) private var displayUnit

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout())
    }

    var body: some View {
        layout {
            Text(reading.capturedAt, format: .dateTime.day().month().year().hour().minute())
            Spacer(minLength: 8)
            Text(reading.weight.displayed(in: displayUnit), format: .reading(.abbreviated)).monospacedDigit()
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
    let domain: ClosedRange<Date>
    let windowDays: Int
    let modelLabel: String
    let unit: UnitMass
    let flagged: Set<UUID>
    @State private var selectedDate: Date?

    private var dayStride: Int {
        let days = domain.upperBound.timeIntervalSince(domain.lowerBound) / 86_400
        return max(1, Int((days / 3).rounded(.up)))
    }

    private var selected: TrendPoint? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    private func value(_ kilograms: Double) -> Double {
        Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unit).value
    }

    private func spoken(_ kilograms: Double) -> String {
        Measurement(value: value(kilograms), unit: unit).formatted(.reading(.wide))
    }

    var body: some View {
        Chart {
            ForEach(points) { point in
                LineMark(x: .value("Date", point.date), y: .value("Weight", value(point.kilograms)), series: .value("Series", "Raw"))
                    .foregroundStyle(Color.body.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .accessibilityHidden(true)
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
                LineMark(x: .value("Date", point.date), y: .value("Average", value(point.kilograms)), series: .value("Series", "Average"))
                    .foregroundStyle(Color.primary.opacity(0.7))
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    .accessibilityLabel(Text("\(windowDays)-day average, \(modelLabel)"))
                    .accessibilityValue(spoken(point.kilograms))
            }
            ForEach(points) { point in
                let isFlagged = flagged.contains(point.id)
                let mark = PointMark(x: .value("Date", point.date), y: .value("Weight", value(point.kilograms)))
                    .symbolSize(60)
                    .accessibilityLabel(Text(point.date, format: .dateTime.day().month().year()))
                    .accessibilityValue(Text(verbatim: isFlagged ? spoken(point.kilograms) + ", " + String(localized: "Workout earlier") : spoken(point.kilograms)))
                if isFlagged {
                    mark.foregroundStyle(Color.activity).symbol(.circle.strokeBorder(lineWidth: 2))
                } else {
                    mark.foregroundStyle(Color.body).symbol(.circle)
                }
            }
            if let selected {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(Color.primary.opacity(0.4))
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        VStack(alignment: .leading) {
                            Text(Measurement(value: value(selected.kilograms), unit: unit), format: .reading(.abbreviated)).monospacedDigit()
                            Text(selected.date, format: .dateTime.day().month().year()).foregroundStyle(.mutedText)
                        }
                        .font(.footnote)
                        .accessibilityHidden(true)
                    }
                    .accessibilityLabel(Text("Selected reading"))
                    .accessibilityValue(Text(verbatim: spoken(selected.kilograms) + ", " + selected.date.formatted(.dateTime.day().month().year())))
            }
        }
        .chartXSelection(value: $selectedDate)
        .chartXScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: dayStride)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel(unit.name(.short, locale: .current))
    }
}

private struct BMIChart: View {
    let estimates: [BMIEstimate]

    private var modelEstimates: [ModelEstimate] {
        estimates.map(\.modelEstimate)
    }

    private func label(_ segment: EstimateSegment) -> String {
        "\(segment.modelIdentifier) v\(segment.modelVersion)"
    }

    var body: some View {
        let segments = ModelEstimate.segments(modelEstimates)
        Chart {
            ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                ForEach(segment.estimates, id: \.self) { estimate in
                    LineMark(x: .value("Date", estimate.date), y: .value("BMI", estimate.value), series: .value("Segment", index))
                        .foregroundStyle(by: .value("Model", label(segment)))
                    PointMark(x: .value("Date", estimate.date), y: .value("BMI", estimate.value))
                        .symbolSize(60)
                        .foregroundStyle(by: .value("Model", label(segment)))
                        .accessibilityLabel(Text(estimate.date, format: .dateTime.day().month().year()))
                        .accessibilityValue(Text(verbatim: estimate.value.formatted(.number.precision(.fractionLength(1))) + ", " + label(segment)))
                }
            }
            ForEach(ModelEstimate.breakInstants(modelEstimates), id: \.self) { instant in
                RuleMark(x: .value("Model changed", instant))
                    .foregroundStyle(Color.primary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .annotation(position: .top, alignment: .leading, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        Text("Model changed").font(.caption2).foregroundStyle(.mutedText)
                    }
                    .accessibilityLabel(Text("Model changed"))
                    .accessibilityValue(Text(instant, format: .dateTime.day().month().year()))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel("kg/m²")
    }
}
