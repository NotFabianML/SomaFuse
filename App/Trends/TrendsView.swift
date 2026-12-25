import Charts
import SomaFuseTrends
import SwiftUI

struct TrendsView: View {
    let model: AppModel

    private var displayUnit: UnitMass {
        model.readings.first?.weight.unit ?? .kilograms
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
                            WeightChart(points: points, rolling: RollingMean.sevenDay.summarize(points), unit: displayUnit)
                                .frame(minHeight: 240)
                                .accessibilityIdentifier("weight-chart")
                        } footer: {
                            Text("Dots are your saved readings. The dashed line is the average of the last 7 days when at least 3 readings exist. Days without readings are left empty.")
                        }
                    }
                }
            }
            .navigationTitle("Trends")
        }
    }
}

private struct WeightChart: View {
    let points: [TrendPoint]
    let rolling: [RollingPoint]
    let unit: UnitMass

    private func value(_ kilograms: Double) -> Double {
        Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unit).value
    }

    private func spoken(_ kilograms: Double) -> String {
        Measurement(value: value(kilograms), unit: unit).formatted(.reading(.wide))
    }

    var body: some View {
        Chart {
            ForEach(points, id: \.self) { point in
                PointMark(x: .value("Date", point.date), y: .value("Weight", value(point.kilograms)))
                    .foregroundStyle(Color.body)
                    .symbol(.circle)
                    .accessibilityLabel(Text(point.date, format: .dateTime.day().month().year()))
                    .accessibilityValue(spoken(point.kilograms))
            }
            ForEach(rolling, id: \.self) { point in
                LineMark(x: .value("Date", point.date), y: .value("7-day average", value(point.kilograms)))
                    .foregroundStyle(Color.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    .accessibilityLabel(Text("7-day average"))
                    .accessibilityValue(spoken(point.kilograms))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel(unit.name(.short, locale: .current))
    }
}
