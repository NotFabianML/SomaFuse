import SomaFuseWatchSync
import SwiftUI

struct GlanceView: View {
    let state: SummaryReceiver.State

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
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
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
            Text("Latest weigh-in")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(summary.weight, format: .weight())
                .font(.title2.weight(.semibold))
                .minimumScaleFactor(0.7)
            Text(summary.date, format: .relative(presentation: .named))
                .font(.footnote)
            if let change = summary.change {
                Text(change, format: .weight(signed: true))
                    .font(.headline)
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
