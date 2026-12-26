import SomaFuseWatchSync
import SwiftUI

struct GlanceView: View {
    let state: SummaryReceiver.State
    let canShowWeightOnFace: Bool
    @Binding var showsWeightOnFace: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                switch state {
                case .empty:
                    message("No shared weigh-ins", systemImage: "scalemass")
                case .unavailable:
                    message("Weigh-in unavailable", systemImage: "exclamationmark.triangle")
                case .phoneUnavailable(let summary):
                    if let summary { SummaryView(summary: summary) }
                    message("iPhone unavailable", systemImage: "iphone.slash")
                case .ready(let summary):
                    SummaryView(summary: summary)
                }
                if canShowWeightOnFace {
                    Toggle("Show weight on watch face", isOn: $showsWeightOnFace)
                        .font(.footnote)
                        .padding(.top, 8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .tint(.green)
        .containerBackground(Color.green.gradient.opacity(0.25), for: .navigation)
    }

    private func message(_ text: LocalizedStringResource, systemImage: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: systemImage).accessibilityHidden(true) }
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}

private struct SummaryView: View {
    let summary: WatchSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Latest weigh-in", systemImage: "scalemass.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tint)
            Text(summary.weight, format: .weight())
                .font(.system(.largeTitle, design: .rounded).weight(.semibold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(summary.date, format: .relative(presentation: .named))
                .font(.footnote)
                .foregroundStyle(.secondary)
            if let change = summary.change {
                Label {
                    Text(change, format: .weight(signed: true))
                } icon: {
                    Image(systemName: change.value < 0 ? "arrow.down.right" : change.value > 0 ? "arrow.up.right" : "arrow.right")
                        .accessibilityHidden(true)
                }
                .font(.headline)
                .padding(.top, 2)
                .accessibilityLabel(Text("Change since last weigh-in"))
                .accessibilityValue(Text(change, format: .weight(signed: true)))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private extension FormatStyle where Self == Measurement<UnitMass>.FormatStyle {
    static func weight(signed: Bool = false) -> Self {
        let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2))
        return .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: signed ? number.sign(strategy: .always()) : number)
    }
}
