import SomaFuseCore
import SomaFuseScience
import SwiftUI

struct LabSummaryView: View {
    let summary: LabSummary
    @Environment(\.displayUnit) private var displayUnit

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(summary.cards.filter { $0.kind == .bodyScore }) { cardLink($0) }
                if let weight = summary.weight {
                    scaleCard(weight: weight)
                }
                ForEach(summary.cards.filter { $0.kind != .bodyScore && !$0.kind.isResearchOnly }) { cardLink($0) }
                let research = summary.cards.filter(\.kind.isResearchOnly)
                if !research.isEmpty {
                    Text("More from research").font(.title3.weight(.semibold)).padding(.top, 8).accessibilityAddTraits(.isHeader)
                    ForEach(research) { cardLink($0) }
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

    private func cardLink(_ card: SummaryCard) -> some View {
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
    @Environment(\.displayUnit) private var displayUnit

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 4))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(card.kind.name).font(.subheadline.weight(.semibold)).foregroundStyle(.mutedText)
            if let only = card.estimates.first, card.estimates.count == 1 {
                VStack(alignment: .leading, spacing: 2) {
                    layout {
                        valueText(only, font: card.kind == .bodyScore ? .system(size: 56, weight: .semibold, design: .rounded) : .system(.largeTitle, design: .rounded, weight: .semibold))
                        unitText(only)
                    }
                    rowCaption(only)
                }
            } else {
                ForEach(card.estimates) { entry in
                    VStack(alignment: .leading, spacing: 2) {
                        layout {
                            Text(entry.isStock ? "Stock app formula" : LocalizedStringKey(entry.shortName)).foregroundStyle(.mutedText)
                            if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                            valueText(entry, font: .title2.weight(.semibold))
                            unitText(entry)
                        }
                        EvidenceChip(entry: entry)
                    }
                }
            }
            if let band = card.band {
                RangeBand(band: band)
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

    @ViewBuilder
    private func rowCaption(_ entry: LabEntry) -> some View {
        if entry.isStock {
            HStack(spacing: 4) {
                Image(systemName: "scalemass")
                Text("Stock app formula")
            }
            .font(.caption)
            .foregroundStyle(.mutedText)
        } else {
            EvidenceChip(entry: entry)
        }
    }

    @ViewBuilder
    private func valueText(_ entry: LabEntry, font: Font) -> some View {
        let value = entry.result ?? 0
        if entry.metric == .bodyType {
            Text((StockBodyType(rawValue: Int(value.rounded())) ?? .balanced).label).font(font).monospacedDigit()
        } else {
            Text(shown(value, entry.metric), format: .number.precision(.fractionLength(entry.metric.fractionDigits)))
                .font(font)
                .monospacedDigit()
        }
    }

    @ViewBuilder
    private func unitText(_ entry: LabEntry) -> some View {
        if entry.metric != .bodyType {
            Text(unitLabel(entry.metric)).foregroundStyle(.mutedText)
        }
    }

    private func shown(_ value: Double, _ metric: Metric) -> Double {
        metric.isMass ? Measurement(value: value, unit: UnitMass.kilograms).displayed(in: displayUnit).value : value
    }

    private func unitLabel(_ metric: Metric) -> String {
        metric.isMass ? displayUnit.mass.symbol : String(localized: metric.unit)
    }
}

private struct EvidenceChip: View {
    let entry: LabEntry

    var body: some View {
        HStack(spacing: 4) {
            switch entry.evidence {
            case .verified:
                Image(systemName: "checkmark.seal").foregroundStyle(Color.body)
                Text("Verified")
            case .unverified:
                Image(systemName: "flask").foregroundStyle(.orange)
                Text("Research estimate")
            case .stockCompatible:
                Image(systemName: "scalemass").foregroundStyle(.mutedText)
                Text("Stock app")
            }
        }
        .font(.caption)
        .foregroundStyle(.mutedText)
    }
}

private struct RangeBand: View {
    let band: SummaryBand

    var body: some View {
        let active = band.range.index(of: band.value)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text("Stock app range")
                Text(verbatim: "·")
                Text(band.range.categories[active].label).fontWeight(.semibold)
            }
            .font(.caption)
            .foregroundStyle(.mutedText)
            HStack(spacing: 3) {
                ForEach(band.range.categories.indices, id: \.self) { index in
                    VStack(spacing: 2) {
                        Image(systemName: "arrowtriangle.down.fill")
                            .font(.system(size: 9))
                            .opacity(index == active ? 1 : 0)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(index == active ? Color.accentColor : Color.secondary.opacity(0.3))
                            .frame(height: 8)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Stock app range"))
        .accessibilityValue(Text(band.range.categories[active].label))
    }
}

private extension Metric {
    var isMass: Bool {
        switch self {
        case .weight, .fatFreeMass, .fatMass, .muscleMass, .skeletalMuscleMass, .referenceWeight, .boneMass, .leanBodyMass: true
        default: false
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
