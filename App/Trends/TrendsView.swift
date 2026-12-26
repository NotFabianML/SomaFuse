import Charts
import SomaFuseHealthContext
import SomaFuseTrends
import SwiftUI

enum TrendRange: String, CaseIterable, Identifiable {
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

    static let recentReadingDays = 7

    static func smallest(covering earliest: Date, now: Date) -> TrendRange {
        allCases.first { $0.start(now: now, earliest: earliest) <= earliest } ?? .all
    }

    func changeText(_ change: String, firstReading: Date, latest: Date) -> Text {
        let age = Calendar.current.dateComponents([.day], from: firstReading, to: latest).day ?? 0
        guard age >= Self.recentReadingDays else { return Text("\(change) since your first reading") }
        switch self {
        case .month: return Text("\(change) in the last month")
        case .quarter: return Text("\(change) in the last 3 months")
        case .year: return Text("\(change) in the last year")
        case .all: return Text("\(change) since your first reading")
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

private extension Color {
    static let sleep = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xB4 / 255, green: 0xAA / 255, blue: 0xFF / 255, alpha: 1)
            : UIColor(red: 0x4A / 255, green: 0x3C / 255, blue: 0xA8 / 255, alpha: 1)
    })
}

struct WeightRollingInputs: Equatable {
    let points: [TrendPoint]
    let window: TrendWindow
    let start: Date
}

enum TrendWindow: Int, CaseIterable, Identifiable {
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
    let showToday: () -> Void
    @AppStorage("trendsWindowDays") private var windowDays = TrendWindow.seven.rawValue
    @AppStorage("trendsRange") private var rangeID = ""
    @State private var metricID = TrendMetric.weight.rawValue

    private var metric: TrendMetric {
        TrendMetric(rawValue: metricID) ?? .weight
    }

    private var window: TrendWindow {
        TrendWindow(rawValue: windowDays) ?? .seven
    }

    private var range: TrendRange {
        TrendRange(rawValue: rangeID) ?? TrendRange.smallest(covering: points.first?.date ?? now, now: now)
    }

    private var rangeSelection: Binding<String> {
        Binding(get: { range.rawValue }, set: { rangeID = $0 })
    }

    @Environment(\.displayUnit) private var displayUnit
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var now = Date.now
    @State private var showDetails = false
    @State private var showsRestingHeartRate = false
    @State private var weightRolling = Memo<WeightRollingInputs, [RollingPoint]>()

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
                    await model.health.refreshRestingHeartRate()
                }
                .navigationTitle("Trends")
                .sectionAccent(Accent.trends)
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
            ContentUnavailableView {
                Label("No trend yet", systemImage: "chart.xyaxis.line")
            } description: {
                Text("Add readings to see them over time.")
            } actions: {
                Button("Go to Today", action: showToday)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("trends-go-today")
            }
        case .ready:
            trends
        }
    }

    @ViewBuilder
    private var rangeAndWindowPickers: some View {
        Picker("Date range", selection: rangeSelection) {
            ForEach(TrendRange.allCases) { option in
                Text(option.label).tag(option.rawValue)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("range-picker")
        VStack(alignment: .leading, spacing: 6) {
            Text("Average window")
                .font(.footnote)
                .foregroundStyle(.mutedText)
                .accessibilityHidden(true)
            Picker("Average window", selection: $windowDays) {
                ForEach(TrendWindow.allCases) { option in
                    Text("\(option.rawValue) d").tag(option.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("window-picker")
        }
    }

    private func rollingWeight(_ points: [TrendPoint], start: Date) -> [RollingPoint] {
        weightRolling.value(for: WeightRollingInputs(points: points, window: window, start: start)) {
            window.rolling.summarize(points).filter { $0.date >= start }
        }
    }

    @ViewBuilder
    private func weightSections(
        allPoints: [TrendPoint],
        rangePoints: [TrendPoint],
        start: Date,
        domain: ClosedRange<Date>,
        flaggedInRange: [Reading],
        shortSleepInRange: Set<UUID>
    ) -> some View {
        if let latest = rangePoints.last {
            Section {
                TrendSummaryCard(latest: latest, points: rangePoints, range: range, unit: displayUnit.mass)
            }
        }
        Section {
            rangeAndWindowPickers
            WeightChart(
                points: rangePoints,
                rolling: rollingWeight(allPoints, start: start),
                domain: domain,
                windowDays: window.rawValue,
                modelLabel: window.modelLabel,
                unit: displayUnit.mass,
                flagged: Set(flaggedInRange.map(\.id)),
                shortSleep: shortSleepInRange,
                showsVariation: showDetails
            )
            .frame(minHeight: 240)
            .accessibilityIdentifier("weight-chart")
            ChartLegend(windowDays: window.rawValue, showsVariation: showDetails, showsWorkout: !flaggedInRange.isEmpty, showsShortSleep: !shortSleepInRange.isEmpty)
            Toggle("Show details", isOn: $showDetails)
                .accessibilityIdentifier("details-toggle")
            if !model.health.restingHeartRateDays.isEmpty {
                Toggle("watchContext.restingHeartRate", isOn: $showsRestingHeartRate)
                    .accessibilityIdentifier("resting-hr-toggle")
                if showsRestingHeartRate {
                    RestingHeartRateChart(days: model.health.restingHeartRateDays.filter { domain.contains($0.day) }, domain: domain)
                        .frame(minHeight: 120)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                        .accessibilityIdentifier("resting-hr-chart")
                }
            }
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Your weight goes up and down daily; the average line shows the real trend.").foregroundStyle(.mutedText)
                if showDetails {
                    Text(verbatim: window.modelLabel).font(.footnote).foregroundStyle(.mutedText)
                }
                DisclaimerText()
            }
        }
    }

    private var trends: some View {
        let allPoints = points
        let start = range.start(now: now, earliest: allPoints.first?.date ?? now)
        let flaggedInRange = flaggedReadings.filter { $0.capturedAt >= start }
        let shortSleepInRange = Set(model.readings.filter { $0.capturedAt >= start && model.health.shortSleepFlags.contains($0.id) }.map(\.id))
        let rangePoints = allPoints.filter { $0.date >= start }
        let domain = start...max(now, start.addingTimeInterval(86_400))
        return List {
            Section {
                Picker("Measure", selection: $metricID) {
                    ForEach(TrendMetric.allCases) { option in
                        Text(option.label).tag(option.rawValue)
                    }
                }
                .accessibilityIdentifier("metric-picker")
            }
            if metric == .weight {
                weightSections(allPoints: allPoints, rangePoints: rangePoints, start: start, domain: domain, flaggedInRange: flaggedInRange, shortSleepInRange: shortSleepInRange)
            } else {
                Section {
                    rangeAndWindowPickers
                }
                CompositionTrendsSections(
                    metric: metric,
                    estimates: model.compositionEstimates,
                    start: start,
                    domain: domain,
                    window: window,
                    showDetails: $showDetails
                )
            }
            if model.bmiEstimates.count >= 2 {
                Section {
                    DisclosureGroup("BMI over time") {
                        BMIChart(estimates: model.bmiEstimates)
                            .frame(minHeight: 200)
                            .accessibilityIdentifier("bmi-chart")
                        Text("A vertical line marks where the formula was updated.").font(.footnote).foregroundStyle(.mutedText)
                    }
                    .accessibilityIdentifier("bmi-disclosure")
                }
            }
            if metric == .weight, !flaggedInRange.isEmpty {
                Section {
                    ForEach(flaggedInRange) { reading in
                        WorkoutFlagRow(reading: reading)
                    }
                } header: {
                    Text("Readings after a workout").foregroundStyle(.tint)
                } footer: {
                    Text("These readings were taken within 24 hours after a workout in Apple Health. Their values are unchanged.").foregroundStyle(.mutedText)
                }
            }
        }
        .settling(value: metricID)
        .settling(value: rangeID)
        .settling(value: showsRestingHeartRate)
    }
}

private struct TrendSummaryCard: View {
    let latest: TrendPoint
    let points: [TrendPoint]
    let range: TrendRange
    let unit: UnitMass

    private func measurement(_ kilograms: Double) -> Measurement<UnitMass> {
        Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unit)
    }

    var body: some View {
        let average = points.map(\.kilograms).reduce(0, +) / Double(points.count)
        VStack(alignment: .leading, spacing: 4) {
            Text("Latest").font(.footnote).foregroundStyle(.mutedText)
            Text(measurement(latest.kilograms), format: .reading(.abbreviated))
                .font(.largeTitle.bold())
                .monospacedDigit()
                .contentTransition(.numericText(value: latest.kilograms))
            if points.count > 1, let first = points.first {
                range.changeText(measurement(latest.kilograms - first.kilograms).formatted(.reading(.abbreviated, signed: true)), firstReading: first.date, latest: latest.date)
                    .accessibilityIdentifier("trend-change")
            }
            Text("Average in this range: \(measurement(average).formatted(.reading(.abbreviated)))")
                .font(.footnote)
                .foregroundStyle(.mutedText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("trend-summary")
    }
}

private struct ChartLegend: View {
    let windowDays: Int
    let showsVariation: Bool
    let showsWorkout: Bool
    let showsShortSleep: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            entry(Text("Each reading"), systemImage: "circle.fill", color: Accent.trends)
            if showsWorkout {
                entry(Text("After a workout"), systemImage: "circle", color: .activity)
            }
            if showsShortSleep {
                entry(Text("Short sleep the night before"), systemImage: "diamond", color: .sleep)
            }
            entry(Text("\(windowDays)-day average"), systemImage: "minus", color: .primary)
            if showsVariation {
                entry(Text("Uncertainty of the average"), systemImage: "square.fill", color: .primary.opacity(0.12))
            }
        }
        .font(.footnote)
    }

    private func entry(_ title: Text, systemImage: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage).foregroundStyle(color)
            title.foregroundStyle(.mutedText)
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
            HStack(spacing: 4) {
                Image(systemName: "figure.run")
                Text("After a workout")
            }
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
    let shortSleep: Set<UUID>
    let showsVariation: Bool
    @State private var selectedDate: Date?

    private var axisValues: AxisMarkValues {
        domain.upperBound.timeIntervalSince(domain.lowerBound) < 4 * 86_400 ? .stride(by: .day) : .automatic(desiredCount: 3)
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
            if showsVariation {
                ForEach(rolling, id: \.self) { point in
                    AreaMark(
                        x: .value("Date", point.date),
                        yStart: .value("Lower", value(point.kilograms - point.standardError)),
                        yEnd: .value("Upper", value(point.kilograms + point.standardError))
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.primary.opacity(0.12))
                    .accessibilityLabel(Text("Uncertainty of the average"))
                    .accessibilityValue(spoken(point.standardError))
                }
            }
            ForEach(rolling, id: \.self) { point in
                LineMark(x: .value("Date", point.date), y: .value("Average", value(point.kilograms)), series: .value("Series", "Average"))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.primary.opacity(0.8))
                    .lineStyle(StrokeStyle(lineWidth: 3))
                    .accessibilityLabel(Text("\(windowDays)-day average, \(modelLabel)"))
                    .accessibilityValue(spoken(point.kilograms))
            }
            ForEach(points) { point in
                let isFlagged = flagged.contains(point.id)
                let isShortSleep = shortSleep.contains(point.id)
                let notes = [
                    isFlagged ? String(localized: "After a workout") : nil,
                    isShortSleep ? String(localized: "Short sleep the night before") : nil
                ].compactMap { $0 }
                let mark = PointMark(x: .value("Date", point.date), y: .value("Weight", value(point.kilograms)))
                    .symbolSize(60)
                    .accessibilityLabel(Text(point.date, format: .dateTime.day().month().year()))
                    .accessibilityValue(Text(verbatim: ([spoken(point.kilograms)] + notes).joined(separator: ", ")))
                if isFlagged {
                    mark.foregroundStyle(Color.activity).symbol(.circle.strokeBorder(lineWidth: 2))
                } else if isShortSleep {
                    mark.foregroundStyle(Color.sleep).symbol(.diamond.strokeBorder(lineWidth: 2))
                } else {
                    mark.foregroundStyle(Accent.trends).symbol(.circle)
                }
            }
            if let selected {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(Color.primary.opacity(0.4))
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        VStack(alignment: .leading) {
                            Text(selected.date, format: .dateTime.day().month().year()).foregroundStyle(.mutedText)
                            Text(Measurement(value: value(selected.kilograms), unit: unit), format: .reading(.abbreviated)).monospacedDigit()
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
            AxisMarks(values: axisValues) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel(unit.name(.short, locale: .current))
    }
}

private struct RestingHeartRateChart: View {
    let days: [DailyValue]
    let domain: ClosedRange<Date>

    private var visible: [DailyValue] {
        days.filter { domain.contains($0.day) }.sorted { $0.day < $1.day }
    }

    private func runs() -> [[DailyValue]] {
        let calendar = Calendar.current
        return visible.reduce(into: [[DailyValue]]()) { runs, day in
            if let last = runs.last?.last, calendar.dateComponents([.day], from: last.day, to: day.day).day == 1 {
                runs[runs.count - 1].append(day)
            } else {
                runs.append([day])
            }
        }
    }

    private func spoken(_ day: DailyValue, afterGap: Bool) -> String {
        let value = String(format: String(localized: "watchContext.restingHeartRate.value"), Int(day.value.rounded()))
        return afterGap ? value + ", " + String(localized: "watchContext.restingHeartRate.gap") : value
    }

    var body: some View {
        Chart {
            ForEach(Array(runs().enumerated()), id: \.offset) { index, run in
                ForEach(Array(run.enumerated()), id: \.offset) { position, day in
                    LineMark(x: .value("Date", day.day), y: .value("bpm", day.value), series: .value("Run", index))
                        .foregroundStyle(Color.primary.opacity(0.8))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    PointMark(x: .value("Date", day.day), y: .value("bpm", day.value))
                        .symbol(.square)
                        .foregroundStyle(Color.primary.opacity(0.8))
                        .accessibilityLabel(Text(day.day, format: .dateTime.day().month().year()))
                        .accessibilityValue(Text(verbatim: spoken(day, afterGap: position == 0 && index > 0)))
                }
            }
        }
        .chartXScale(domain: domain)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel("watchContext.restingHeartRate.axis")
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
                RuleMark(x: .value("Formula updated", instant))
                    .foregroundStyle(Color.primary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .annotation(position: .top, alignment: .leading, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        Text("Formula updated").font(.caption2).foregroundStyle(.mutedText)
                    }
                    .accessibilityLabel(Text("Formula updated"))
                    .accessibilityValue(Text(instant, format: .dateTime.day().month().year()))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel("kg/m²")
    }
}
