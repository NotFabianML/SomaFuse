import SomaFuseSession
import SwiftUI

struct ScaleWeighInView: View {
    let save: @MainActor (ScaleMeasurement) async throws -> Void
    let enterManually: () -> Void
    let cancel: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.displayUnit) private var displayUnit
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = Phase.scanning
    @State private var isSaving = false
    @State private var saveFailed = false
    @State private var saved = false
    @State private var stage = WeighInStage.searching

    private enum Phase {
        case scanning
        case reviewing(ScaleMeasurement)
        case failed(SessionFailure, LocalizedStringResource)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Weigh with scale")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", action: cancel)
                            .disabled(isSaving)
                            .accessibilityIdentifier("scale-cancel")
                    }
                }
        }
        .interactiveDismissDisabled(isSaving || saved)
        .task { await scan() }
        .sensoryFeedback(.success, trigger: saved) { _, saved in saved }
        .onChange(of: saved) {
            if saved { AccessibilityNotification.Announcement(String(localized: "Reading saved")).post() }
        }
        .task(id: saved) {
            guard saved else { return }
            try? await Task.sleep(for: .seconds(UIAccessibility.isVoiceOverRunning ? 2.5 : 1.2))
            guard !Task.isCancelled else { return }
            cancel()
        }
    }

    private var phaseAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .snappy(duration: 0.35)
    }

    private var phaseTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96))
    }

    @ViewBuilder
    private var content: some View {
        if saved {
            WeighInStageView(stage: .saved)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("scale-saved")
                .transition(phaseTransition)
        } else {
            phaseContent
        }
    }

    @ViewBuilder
    private var phaseContent: some View {
        switch phase {
        case .scanning:
            VStack(spacing: 24) {
                WeighInStageView(stage: stage)
                    .accessibilityIdentifier("scale-progress")
                Button("Enter weight manually", action: enterManually)
                    .accessibilityIdentifier("scale-manual")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(phaseTransition)
        case .reviewing(let measurement):
            List {
                Section {
                    if let weight = measurement.weight?.displayed(in: displayUnit) {
                        Text(weight, format: .reading(.abbreviated))
                            .font(.largeTitle.weight(.semibold))
                            .monospacedDigit()
                            .accessibilityLabel(Text(weight, format: .reading(.wide)))
                            .accessibilityIdentifier("scale-value")
                    }
                    if measurement.impedanceOhms == nil {
                        Text("Weight only. No body-composition data came with this reading.")
                    } else {
                        Text("Weight and impedance received.")
                    }
                    Text("Source: \(measurement.sourceLabel)")
                        .accessibilityIdentifier("scale-source")
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 12) {
                    Text("Someone else may have stepped on this scale. Save the reading only if it is yours.")
                        .font(.footnote)
                        .foregroundStyle(.mutedText)
                        .multilineTextAlignment(.center)
                    if saveFailed {
                        ErrorLabel(message: "The reading could not be saved. Try again.")
                    }
                    Button {
                        Task { await submit(measurement) }
                    } label: {
                        if isSaving {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            Text("This reading is mine").foregroundStyle(.onBody).frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isSaving || saved)
                    .accessibilityIdentifier("scale-confirm")
                    Button("Not mine", action: cancel)
                        .frame(maxWidth: .infinity)
                        .disabled(isSaving || saved)
                        .accessibilityIdentifier("scale-discard")
                }
                .padding()
                .background(.bar)
            }
            .transition(phaseTransition)
        case .failed(let failure, let message):
            List {
                Section {
                    ErrorLabel(message: message)
                        .accessibilityIdentifier("scale-failure")
                }
                Section {
                    if failure == .permissionDenied {
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                        .accessibilityIdentifier("scale-settings")
                    }
                    Button("Enter weight manually", action: enterManually)
                        .accessibilityIdentifier("scale-manual")
                }
            }
            .transition(phaseTransition)
        }
    }

    private func scan() async {
        guard case .scanning = phase else { return }
        let (updates, sink) = AsyncStream<SessionProgress>.makeStream()
        let listener = Task { for await update in updates { stage = WeighInStage(update) } }
        let result = await ScaleWeighIn.run { sink.yield($0) }
        sink.finish()
        await listener.value
        guard !Task.isCancelled else { return }
        switch result {
        case .measured(let measurement):
            withAnimation(phaseAnimation) {
                phase = .reviewing(measurement)
            }
        case .failed(let failure):
            guard let message = failure.message else { return cancel() }
            withAnimation(phaseAnimation) {
                phase = .failed(failure, message)
            }
        }
    }

    private func submit(_ measurement: ScaleMeasurement) async {
        guard !isSaving, !saved else { return }
        isSaving = true
        saveFailed = false
        defer { isSaving = false }
        do {
            try await save(measurement)
            withAnimation(phaseAnimation) {
                saved = true
            }
        } catch is CancellationError {
        } catch {
            saveFailed = true
        }
    }
}
