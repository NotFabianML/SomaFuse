import Charts
import SomaFuseCore
import SomaFuseTrends
import SwiftUI

enum TrendMetric: String, CaseIterable, Identifiable {
    case weight
    case bodyFat
    case muscleMass
    case bodyWater
    case restingEnergy

    var id: String { rawValue }

    var kind: SummaryKind? {
        switch self {
        case .weight: nil
        case .bodyFat: .bodyFat
        case .muscleMass: .muscleMass
        case .bodyWater: .bodyWater
        case .restingEnergy: .restingEnergy
        }
    }

    var metric: Metric? { kind?.primaryMetrics.first }

    var label: LocalizedStringResource { kind?.name ?? "Weight" }
}

private extension Color {
    static func series(_ index: Int) -> Color {
        let palette: [(light: UInt32, dark: UInt32)] = [
            (0x1F5FA8, 0x7FB4F0), (0xA34214, 0xFF9B63), (0x6B3FA0, 0xC4A5F0), (0x7A5C00, 0xE8C95A)
        ]
        let entry = palette[index % palette.count]
        return Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? entry.dark : entry.light
            return UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

private struct ModelLine: Identifiable {
    let name: String
    let color: Color
    let estimates: [CompositionEstimate]
    let rolling: [TrendSegment]

    var id: String { name }
    var unit: MeasurementUnit { estimates[0].unit }
    var modelEstimates: [ModelEstimate] { estimates.map(\.modelEstimate) }

    func inRange(from start: Date) -> ModelLine {
        ModelLine(name: name, color: color, estimates: estimates.filter { $0.date >= start }, rolling: rolling)
    }
}

private struct CompositionInputs: Equatable {
    let metric: TrendMetric
    let estimates: [CompositionEstimate]
    let start: Date
    let window: TrendWindow
    let displayUnit: DisplayUnit
}

private struct CompositionDerived {
    let lines: [ModelLine]
    let visible: [ModelLine]
    let breaks: [Date]
    let pairs: [PairedDifference]

    init(_ inputs: CompositionInputs) {
        let grouped = Dictionary(grouping: inputs.estimates.filter { $0.metric == inputs.metric.metric }, by: \.seriesName)
        let ordered = grouped.values.sorted { ($0[0].isStock ? 0 : 1, $0[0].seriesName) < ($1[0].isStock ? 0 : 1, $1[0].seriesName) }
        lines = ordered.enumerated().map { index, group in
            let sorted = group.sorted { $0.date < $1.date }
            return ModelLine(
                name: group[0].seriesName,
                color: .series(index),
                estimates: sorted,
                rolling: inputs.window.rolling.summarize(sorted.map(\.modelEstimate))
            )
        }
        visible = lines.map { $0.inRange(from: inputs.start) }.filter { !$0.estimates.isEmpty }
        breaks = lines.flatMap { ModelEstimate.breakInstants($0.modelEstimates) }.filter { $0 >= inputs.start }
        pairs = pairedDifferences(series: visible.map { line in
            ModelSeries(name: line.name, values: line.estimates.map {
                SessionValue(sessionID: $0.sessionID, value: Self.displayValue($0.value, $0.unit, inputs.displayUnit))
            })
        })
    }

    static func displayValue(_ raw: Double, _ unit: MeasurementUnit, _ displayUnit: DisplayUnit) -> Double {
        unit.mass.map { Measurement(value: raw, unit: $0).converted(to: displayUnit.mass).value } ?? raw
    }
}

struct CompositionTrendsSections: View {
    let metric: TrendMetric
    let estimates: [CompositionEstimate]
    let start: Date
    let domain: ClosedRange<Date>
    let window: TrendWindow
    @Binding var showDetails: Bool
    @Environment(\.displayUnit) private var displayUnit

    @State private var memo = Memo<CompositionInputs, CompositionDerived>()

    private var derived: CompositionDerived {
        memo.value(for: CompositionInputs(metric: metric, estimates: estimates, start: start, window: window, displayUnit: displayUnit)) {
            CompositionDerived(CompositionInputs(metric: metric, estimates: estimates, start: start, window: window, displayUnit: displayUnit))
        }
    }

    private func value(_ estimate: CompositionEstimate) -> Double {
        value(estimate.value, estimate.unit)
    }

    private func value(_ raw: Double, _ unit: MeasurementUnit) -> Double {
        CompositionDerived.displayValue(raw, unit, displayUnit)
    }

    private var unitLabel: String {
        metric.metric == .muscleMass ? displayUnit.mass.name(.short, locale: .current) : String(localized: metric.metric?.unit ?? "")
    }

    private var fractionDigits: Int { metric.metric?.fractionDigits ?? 1 }

    var body: some View {
        let derived = self.derived
        if derived.visible.isEmpty {
            Section {
                ContentUnavailableView(
                    "No estimates yet",
                    systemImage: "chart.xyaxis.line",
                    description: Text("Weigh in on the scale with your profile filled in to see this over time.")
                )
            }
        } else {
            Section {
                chart(derived)
                    .frame(minHeight: 240)
                    .accessibilityIdentifier("composition-chart")
                legend(derived.visible)
                Toggle("Show details", isOn: $showDetails)
                    .accessibilityIdentifier("details-toggle")
            } footer: {
                Text("A vertical line marks where the formula was updated.").foregroundStyle(.mutedText)
            }
            differences(derived.pairs)
        }
    }

    private func chart(_ derived: CompositionDerived) -> some View {
        Chart {
            ForEach(derived.lines) { line in
                ForEach(Array(line.rolling.enumerated()), id: \.offset) { index, segment in
                    let windows = segment.windows.filter { $0.date >= start }
                    if showDetails {
                        ForEach(windows, id: \.self) { point in
                            AreaMark(
                                x: .value("Date", point.date),
                                yStart: .value("Lower", value(point.mean - point.standardError, line.unit)),
                                yEnd: .value("Upper", value(point.mean + point.standardError, line.unit)),
                                series: .value("Series", "\(line.name)-band-\(index)")
                            )
                            .foregroundStyle(line.color.opacity(0.18))
                            .accessibilityLabel(Text("Uncertainty of the average"))
                            .accessibilityValue(Text(verbatim: value(point.standardError, line.unit).formatted(.number.precision(.fractionLength(fractionDigits)))))
                        }
                    }
                    ForEach(windows, id: \.self) { point in
                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Average", value(point.mean, line.unit)),
                            series: .value("Series", "\(line.name)-\(index)")
                        )
                        .foregroundStyle(line.color)
                        .lineStyle(StrokeStyle(lineWidth: 3))
                        .accessibilityLabel(Text("\(line.name), \(window.rawValue)-day average"))
                        .accessibilityValue(Text(verbatim: value(point.mean, line.unit).formatted(.number.precision(.fractionLength(fractionDigits)))))
                    }
                }
                ForEach(line.inRange(from: start).estimates, id: \.self) { estimate in
                    PointMark(x: .value("Date", estimate.date), y: .value("Value", value(estimate)))
                        .symbolSize(60)
                        .foregroundStyle(line.color)
                        .accessibilityLabel(Text(verbatim: line.name))
                        .accessibilityValue(Text(verbatim: value(estimate).formatted(.number.precision(.fractionLength(fractionDigits))) + ", " + estimate.date.formatted(.dateTime.day().month().year())))
                }
            }
            ForEach(derived.breaks, id: \.self) { instant in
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
        .chartXScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel(unitLabel)
    }

    private func legend(_ lines: [ModelLine]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(lines) { line in
                HStack(spacing: 8) {
                    Image(systemName: "circle.fill").foregroundStyle(line.color)
                    Text(verbatim: line.name).foregroundStyle(.mutedText)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("legend-\(line.name)")
            }
            HStack(spacing: 8) {
                Image(systemName: "minus").foregroundStyle(.primary)
                Text("\(window.rawValue)-day average").foregroundStyle(.mutedText)
            }
            .accessibilityElement(children: .combine)
            if showDetails {
                HStack(spacing: 8) {
                    Image(systemName: "square.fill").foregroundStyle(.primary.opacity(0.12))
                    Text("Uncertainty of the average").foregroundStyle(.mutedText)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.footnote)
    }

    @ViewBuilder
    private func differences(_ pairs: [PairedDifference]) -> some View {
        Section {
            ForEach(pairs, id: \.self) { pair in
                HStack(spacing: 8) {
                    Image(systemName: "arrow.left.arrow.right")
                    Text("\(pair.first) vs \(pair.second): \(pair.mean.formatted(.number.precision(.fractionLength(fractionDigits)).sign(strategy: .always()))) ± \(pair.standardDeviation.formatted(.number.precision(.fractionLength(fractionDigits)))) \(unitLabel)")
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("model-difference")
            }
            if pairs.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                    Text("Differences appear once two formulas share at least 3 readings.")
                }
                .foregroundStyle(.mutedText)
            }
        } header: {
            Text("Differences between formulas").foregroundStyle(.mutedText)
        } footer: {
            VStack(alignment: .leading) {
                Text("Mean ± SD of A − B")
                Text("Differences between formulas, not accuracy. Accuracy needs a reference measurement such as DXA.")
            }
            .foregroundStyle(.mutedText)
        }
    }
}
