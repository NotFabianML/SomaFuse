import SomaFuseCore
import SomaFuseSession
import SwiftUI

enum WeighInStage: Equatable {
    case searching
    case measuring(Measurement<UnitMass>?)
    case locked(Measurement<UnitMass>?)
    case impedance(Measurement<UnitMass>?)
    case saved

    init(_ progress: SessionProgress) {
        switch progress {
        case .weighing(let value, let unit): self = .measuring(unit.mass.map { Measurement(value: value, unit: $0) })
        case .locked(let candidate): self = .locked(candidate.unit.mass.map { Measurement(value: candidate.weight, unit: $0) })
        case .awaitingImpedance(let candidate):
            self = .impedance(candidate.unit.mass.map { Measurement(value: candidate.weight, unit: $0) })
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .searching: "Looking for your scale"
        case .measuring: "Weighing"
        case .locked: "Scale found. Hold still."
        case .impedance: "Measuring body composition. Stay barefoot on the scale."
        case .saved: "Reading saved"
        }
    }

    fileprivate var systemImage: String {
        switch self {
        case .searching: "dot.radiowaves.left.and.right"
        case .measuring: "scalemass"
        case .locked: "lock.fill"
        case .impedance: "bolt.heart"
        case .saved: "checkmark.circle.fill"
        }
    }

    fileprivate var weight: Measurement<UnitMass>? {
        switch self {
        case .measuring(let weight), .locked(let weight), .impedance(let weight): weight
        case .searching, .saved: nil
        }
    }
}

struct WeighInStageView: View {
    let stage: WeighInStage

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayUnit) private var displayUnit

    @ScaledMetric(relativeTo: .largeTitle) private var iconSize = 44.0

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                if stage == .searching { RadarRings(animated: !reduceMotion) }
                Image(systemName: stage.systemImage)
                    .font(.system(size: iconSize, weight: .semibold))
                    .foregroundStyle(.tint)
                    .symbolEffect(.variableColor.iterative, isActive: stage == .searching || isImpedance)
                    .symbolEffect(.pulse, isActive: isMeasuring)
                    .symbolEffect(.bounce, value: stage.systemImage)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 160, height: 160)
            .accessibilityHidden(true)
            Text(stage.title)
                .font(.headline)
                .multilineTextAlignment(.center)
            if let weight = stage.weight?.displayed(in: displayUnit) {
                Text(weight, format: .reading(.abbreviated))
                    .font(isMeasuring ? .title2 : .largeTitle.weight(.semibold))
                    .foregroundStyle(isMeasuring ? .secondary : .primary)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: weight.value))
                    .animation(reduceMotion ? nil : .snappy, value: weight.value)
                if isMeasuring {
                    Text("Still measuring…")
                        .font(.caption)
                        .foregroundStyle(.mutedText)
                }
            } else if stage == .searching {
                Text("Step onto the scale barefoot and stay there until it finishes.")
                    .font(.callout)
                    .foregroundStyle(.mutedText)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .symbolEffectsRemoved(reduceMotion)
        .animation(reduceMotion ? nil : .default, value: stage.systemImage)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(stage.title))
        .accessibilityValue(stage.weight.map { Text($0.displayed(in: displayUnit), format: .reading(.wide)) } ?? Text(verbatim: ""))
        .onChange(of: stage.systemImage) {
            if stage != .saved { AccessibilityNotification.Announcement(String(localized: stage.title)).post() }
        }
    }

    private var isMeasuring: Bool {
        if case .measuring = stage { true } else { false }
    }

    private var isImpedance: Bool {
        if case .impedance = stage { true } else { false }
    }
}

private struct RadarRings: View {
    let animated: Bool
    @State private var expanded = false

    var body: some View {
        ZStack {
            ForEach(0..<3) { ring in
                Circle()
                    .stroke(.tint.opacity(0.5), lineWidth: 2)
                    .scaleEffect(animated && expanded ? 1 : 0.4 + Double(ring) * 0.2)
                    .opacity(animated && expanded ? 0 : 0.8 - Double(ring) * 0.2)
                    .animation(
                        animated ? .easeOut(duration: 1.8).repeatForever(autoreverses: false).delay(Double(ring) * 0.6) : nil,
                        value: expanded)
            }
        }
        .onAppear { expanded = true }
        .onDisappear { expanded = false }
    }
}
