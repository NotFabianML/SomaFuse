import SomaFuseCore
import SwiftUI

struct LabSummaryView: View {
    let summary: LabSummary
    @Environment(\.displayUnit) private var displayUnit

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(summary.cards) { card in
                    NavigationLink {
                        List {
                            ForEach(card.detail) { LabEntryView(entry: $0, offersHeight: false) {} }
                        }
                        .navigationTitle(Text(card.kind.name))
                    } label: {
                        SummaryCardView(card: card)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("summary-card-\(card.kind.identifier)")
                }
                if let weight = summary.weight {
                    scaleCard(weight: weight)
                }
                if !summary.unavailable.isEmpty {
                    unavailableCard
                }
                DisclaimerText(text: "Estimates come from published equations not validated for this scale. They may differ from other apps.")
                    .padding(.horizontal, 4)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }

    private func scaleCard(weight: Measurement<UnitMass>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(summary.weightIsMeasured ? "From your scale" : "Latest reading").font(.headline)
            if !summary.weightIsMeasured {
                HStack(spacing: 4) {
                    Image(systemName: "hand.point.up")
                    Text("Manual reading")
                }
                .font(.callout)
                .foregroundStyle(.mutedText)
            }
            HStack(alignment: .firstTextBaseline) {
                Text("Weight").foregroundStyle(.mutedText)
                Spacer()
                Text(weight.displayed(in: displayUnit), format: .reading(.abbreviated))
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
            }
            HStack(alignment: .firstTextBaseline) {
                Text("Impedance").foregroundStyle(.mutedText)
                Spacer()
                if let ohms = summary.impedanceOhms {
                    Text(ohms, format: .number.precision(.fractionLength(0)))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                    + Text(verbatim: " Ω").font(.title3.weight(.semibold))
                } else {
                    Text(verbatim: "—").font(.title3)
                }
            }
            Text(summary.impedanceOhms == nil
                 ? "Weigh barefoot on the scale to measure it."
                 : "Impedance measured through your feet; used for the estimates above.")
                .font(.callout)
                .foregroundStyle(.mutedText)
        }
        .summaryCardStyle()
        .accessibilityElement(children: .combine)
    }

    private var unavailableCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Not available yet").font(.headline)
            ForEach(summary.unavailable) { row in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "info.circle").foregroundStyle(.mutedText)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.reason.text)
                        Text(row.kinds.map { String(localized: $0.name) }.formatted(.list(type: .and, width: .narrow)))
                            .font(.callout)
                            .foregroundStyle(.mutedText)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .summaryCardStyle()
    }
}

private struct SummaryCardView: View {
    let card: SummaryCard
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 4))
    }
    @Environment(\.displayUnit) private var displayUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            layout {
                Text(card.kind.name).font(.subheadline.weight(.semibold)).foregroundStyle(.mutedText)
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                badge
            }
            if let only = card.estimates.first, card.estimates.count == 1 {
                layout {
                    Text(shown(only.result ?? 0, only.metric), format: .number.precision(.fractionLength(only.metric.fractionDigits)))
                        .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                    Text(unitLabel(only.metric)).foregroundStyle(.mutedText)
                }
            } else {
                ForEach(card.estimates) { entry in
                    layout {
                        Text(verbatim: entry.shortName).foregroundStyle(.mutedText)
                        if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                        Text(shown(entry.result ?? 0, entry.metric), format: .number.precision(.fractionLength(entry.metric.fractionDigits)))
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Text(unitLabel(entry.metric)).foregroundStyle(.mutedText)
                    }
                }
            }
            Text(card.kind.meaning).font(.callout)
            if let alternative = card.alternative, let value = alternative.result {
                Text("\(value, format: .number.precision(.fractionLength(alternative.metric.fractionDigits))) L of water")
                    .font(.callout)
                    .foregroundStyle(.mutedText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .summaryCardStyle()
        .accessibilityElement(children: .combine)
    }

    private func shown(_ value: Double, _ metric: Metric) -> Double {
        metric.isMass ? Measurement(value: value, unit: UnitMass.kilograms).displayed(in: displayUnit).value : value
    }

    private func unitLabel(_ metric: Metric) -> String {
        metric.isMass ? displayUnit.mass.symbol : String(localized: metric.unit)
    }

    private var badge: some View {
        HStack(spacing: 4) {
            if card.estimates.allSatisfy(\.isVerified) {
                Image(systemName: "checkmark.seal").foregroundStyle(Color.body)
                Text("Verified")
            } else {
                Image(systemName: "flask").foregroundStyle(.orange)
                Text("Estimate")
            }
        }
        .font(.caption)
        .foregroundStyle(.mutedText)
    }
}

private extension Metric {
    var isMass: Bool {
        switch self {
        case .bodyMassIndex, .bodyFatPercentage, .bodyWaterPercentage, .totalBodyWater, .restingEnergy: false
        default: true
        }
    }
}

private extension View {
    func summaryCardStyle() -> some View {
        padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}
