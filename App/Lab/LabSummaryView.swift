import SomaFuseCore
import SomaFuseHealthContext
import SomaFuseScience
import SwiftUI

struct LabSummaryView: View {
    let summary: LabSummary
    let energy: DailyEnergyEstimate?
    let fusion: FusionMetrics
    let addHeight: () -> Void
    @Environment(\.displayUnit) private var displayUnit

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(summary.cards.filter { $0.kind == .bodyScore && !$0.isResearchOnly }) { cardLink($0) }
                if let weight = summary.weight {
                    scaleCard(weight: weight)
                }
                ForEach(summary.cards.filter { $0.kind != .bodyScore && !$0.isResearchOnly }) { cardLink($0) }
                let research = summary.cards.filter(\.isResearchOnly)
                if !research.isEmpty {
                    Text("More from research").font(.title3.weight(.semibold)).padding(.top, 8).accessibilityAddTraits(.isHeader)
                    ForEach(research) { cardLink($0) }
                }
                if let vo2 = fusion.vo2 {
                    VO2PerFFMCard(vo2: vo2)
                }
                if let energy {
                    DailyEnergyCard(energy: energy)
                }
                EnergyBalanceCard(result: fusion.energy)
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
        let previous = summary.previousReadings
        return VStack(alignment: .leading, spacing: 8) {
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
            LabChangeLine(
                metric: .weight,
                value: weight.converted(to: .kilograms).value,
                previousValue: previous?.weight?.converted(to: .kilograms).value
            )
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
            LabChangeLine(metric: .impedanceMagnitude, value: summary.impedanceOhms, previousValue: previous?.impedanceOhms)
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
                if row.reason == .addHeight {
                    Button("Add height", systemImage: "ruler", action: addHeight)
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("summary-add-height")
                }
            }
        }
        .summaryCardStyle()
    }
}

private struct DailyEnergyCard: View {
    let energy: DailyEnergyEstimate

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("watchContext.energy.title").font(.subheadline.weight(.semibold)).foregroundStyle(.mutedText)
            (Text(energy.totalKilocalories, format: .number.precision(.fractionLength(0)))
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .monospacedDigit()
             + Text(verbatim: " kcal/day").foregroundStyle(.mutedText))
            line("watchContext.energy.bmr", detail: "Cunningham", value: energy.basalKilocalories)
            line("watchContext.energy.active", detail: nil, value: energy.meanActiveKilocalories)
            Text(String(format: String(localized: "watchContext.energy.coverage"), energy.daysWithData)).font(.caption).foregroundStyle(.mutedText)
            HStack(spacing: 4) {
                Image(systemName: "flask").foregroundStyle(.orange)
                Text("Research estimate")
            }
            .font(.caption)
            .foregroundStyle(.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .summaryCardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("summary-card-dailyEnergy")
    }

    private func line(_ title: LocalizedStringKey, detail: String?, value: Double) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                if let detail { Text(verbatim: detail).font(.caption) }
            }
            .foregroundStyle(.mutedText)
            Spacer()
            Text(value, format: .number.precision(.fractionLength(0))).monospacedDigit()
        }
        .font(.callout)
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
                    LabChangeLine(only)
                    rowCaption(only)
                }
            } else {
                ForEach(card.estimates) { entry in
                    VStack(alignment: .leading, spacing: 2) {
                        layout {
                            Text(entry.isStock ? "From your scale's app" : LocalizedStringKey(entry.shortName)).foregroundStyle(.mutedText)
                            if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                            valueText(entry, font: .title2.weight(.semibold))
                            unitText(entry)
                        }
                        LabChangeLine(entry)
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
                LabChangeLine(alternative)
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
                Text("From your scale's app")
            }
            .font(.caption)
            .foregroundStyle(.mutedText)
        } else {
            EvidenceChip(entry: entry)
        }
    }

    private func valueText(_ entry: LabEntry, font: Font) -> some View {
        entry.metric.valueText(entry.result ?? 0, in: displayUnit)
            .font(font)
            .monospacedDigit()
    }

    @ViewBuilder
    private func unitText(_ entry: LabEntry) -> some View {
        if let unit = entry.metric.unitLabel(in: displayUnit) {
            Text(verbatim: unit).foregroundStyle(.mutedText)
        }
    }
}

struct LabChangeLine: View {
    let metric: Metric
    let value: Double?
    let previousValue: Double?
    @Environment(\.displayUnit) private var displayUnit
    @Environment(\.locale) private var locale

    var body: some View {
        if let value, let previousValue {
            if metric == .bodyType, value != previousValue {
                line("arrow.left.arrow.right", text: Text("Changed since last"), spoken: Text("Changed since previous reading"))
                    .settling(value: value)
            } else {
                let change = metric.displayValue(value - previousValue, in: displayUnit)
                let scale = pow(10.0, Double(digits))
                let rounded = (change * scale).rounded(.toNearestOrEven) / scale
                let signed = formatted(rounded, signed: true)
                let magnitude = formatted(abs(rounded), signed: false)
                line(
                    rounded == 0 ? "equal" : (rounded > 0 ? "arrow.up.right" : "arrow.down.right"),
                    text: rounded == 0 ? Text("since last") : Text("\(signed) since last"),
                    spoken: spokenChange(rounded, magnitude: magnitude),
                    favorability: favorability(of: rounded)
                )
                .settling(value: rounded)
            }
        }
    }

    private func favorability(of change: Double) -> Bool? {
        switch metric.preferredDirection {
        case .neutral: nil
        case .up: change == 0 ? nil : change > 0
        case .down: change == 0 ? nil : change < 0
        }
    }

    private func spokenChange(_ change: Double, magnitude: String) -> Text {
        if change == 0 { return Text("No change since previous reading") }
        if change > 0 { return Text("Up \(magnitude) since previous reading") }
        return Text("Down \(magnitude) since previous reading")
    }

    private var digits: Int {
        switch metric {
        case .weight: 2
        case .impedanceMagnitude: 0
        default: metric.fractionDigits
        }
    }

    private func formatted(_ value: Double, signed: Bool) -> String {
        if metric == .weight {
            return Measurement(value: value, unit: displayUnit.mass)
                .formatted(.reading(.abbreviated, signed: signed).locale(locale))
        }
        let number = value.formatted(
            .number.precision(.fractionLength(digits))
                .sign(strategy: signed ? .always() : .automatic)
                .locale(locale)
        )
        let unit = metric == .impedanceMagnitude ? "Ω" : metric.unitLabel(in: displayUnit)
        return unit.map { "\(number) \($0)" } ?? number
    }

    private func line(_ symbol: String, text: Text, spoken: Text, favorability: Bool? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: symbol).accessibilityHidden(true)
            text.contentTransition(.numericText())
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption)
        .foregroundStyle(favorability.map { $0 ? AnyShapeStyle(Color.body) : AnyShapeStyle(Color.unfavorable) } ?? AnyShapeStyle(.secondary))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(favorability.map { spoken + Text(verbatim: ", ") + Text($0 ? "lab.change.favorable" : "lab.change.unfavorable") } ?? spoken)
    }
}

extension LabChangeLine {
    init(_ entry: LabEntry) {
        self.init(metric: entry.metric, value: entry.result, previousValue: entry.previousValue)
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
                Text("From your scale's app")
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
                Text("Scale app range")
                Text(verbatim: "·")
                Text(band.range.categories[active].label).fontWeight(.semibold)
            }
            .font(.caption)
            .foregroundStyle(.mutedText)
            HStack(spacing: 3) {
                ForEach(band.range.categories.indices, id: \.self) { index in
                    VStack(spacing: 2) {
                        Image(systemName: "arrowtriangle.down.fill")
                            .font(.caption2)
                            .imageScale(.small)
                            .opacity(index == active ? 1 : 0)
                            .accessibilityHidden(true)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(index == active ? Color.accentColor : Color.secondary.opacity(0.3))
                            .frame(height: 8)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            .settling(value: active)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Scale app range"))
        .accessibilityValue(Text(band.range.categories[active].label))
    }
}

extension View {
    func summaryCardStyle() -> some View {
        padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}
