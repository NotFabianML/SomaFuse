import SomaFuseTrends
import SwiftUI

struct VO2PerFFMCard: View {
    let vo2: VO2PerFFM
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("fusion.vo2ffm.title").font(.subheadline.weight(.semibold)).foregroundStyle(.mutedText)
            switch vo2 {
            case .value(let result, let model):
                let value = result.roundedMillilitersPerKilogramFFMPerMinute
                (Text(value, format: .number.precision(.fractionLength(1)))
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                 + Text(verbatim: " ") + Text("fusion.vo2ffm.unit").foregroundStyle(.mutedText))
                    .settling(value: value)
                Text(String(
                    format: String(localized: "fusion.vo2ffm.source"),
                    result.sample.date.formatted(.dateTime.year().month().day().locale(locale)),
                    model
                ))
                .font(.callout)
                .foregroundStyle(.mutedText)
                Text("fusion.vo2ffm.withinPerson").font(.caption).foregroundStyle(.mutedText)
            case .needsFatFreeMass:
                Text("fusion.vo2ffm.needsFFM").font(.callout)
            case .needsVO2Max(let days):
                Text(String(format: String(localized: "fusion.vo2ffm.needsVO2"), days)).font(.callout)
            }
            Text("fusion.estimateNote").font(.caption).foregroundStyle(.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .summaryCardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("summary-card-fusionVO2")
    }
}

struct EnergyBalanceCard: View {
    let result: Result<EnergyBalanceIndicator, EnergyBalanceIndicator.UnavailableReason>
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("fusion.energy.title").font(.subheadline.weight(.semibold)).foregroundStyle(.mutedText)
            switch result {
            case .success(let indicator):
                indicatorBody(indicator)
            case .failure(let reason):
                Text("fusion.energy.needMore").font(.callout)
                if let shortfall = shortfall(reason) {
                    Text(shortfall).font(.callout).foregroundStyle(.mutedText)
                }
            }
            Text("fusion.energy.explain").font(.caption).foregroundStyle(.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .summaryCardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("summary-card-energyBalance")
    }

    @ViewBuilder
    private func indicatorBody(_ indicator: EnergyBalanceIndicator) -> some View {
        let kilocalories = indicator.kilocaloriesPerDay.rounded()
        (Text(kilocalories, format: .number.precision(.fractionLength(0)).sign(strategy: .always()))
            .font(.system(.largeTitle, design: .rounded, weight: .semibold))
            .monospacedDigit()
         + Text(verbatim: " kcal/day").foregroundStyle(.mutedText))
            .settling(value: kilocalories)
        if kilocalories != 0 {
            Text(kilocalories > 0 ? "fusion.energy.surplus" : "fusion.energy.deficit").font(.callout)
        }
        Text(String(
            format: String(localized: "fusion.energy.slope"),
            indicator.slopeKilogramsPerWeek.formatted(.number.precision(.fractionLength(2)).sign(strategy: .always()).locale(locale))
        ))
        .font(.callout)
        Text(String(
            format: String(localized: "fusion.energy.window"), indicator.weighInCount, indicator.windowDays
        ))
        .font(.callout)
        .foregroundStyle(.mutedText)
        Text((indicator.firstDay..<indicator.lastDay).formatted(.interval.month().day().locale(locale)))
            .font(.caption)
            .foregroundStyle(.mutedText)
    }

    private func shortfall(_ reason: EnergyBalanceIndicator.UnavailableReason) -> String? {
        guard case .insufficientWeighIns(let weighIns, let days, let span) = reason else { return nil }
        if weighIns > 0 { return String(format: String(localized: "fusion.energy.needMoreWeighIns"), weighIns) }
        let missingDays = max(days, span)
        return missingDays > 0 ? String(format: String(localized: "fusion.energy.needMoreDays"), missingDays) : nil
    }
}
