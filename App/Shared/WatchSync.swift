import Foundation
import Observation
import SomaFuseWatchSync
import WatchConnectivity

@Observable
final class WatchSync: NSObject {
    static let enabledKey = "watchSharingEnabled"

    private(set) var isEnabled: Bool
    @ObservationIgnored private var readings: [Reading] = []
    @ObservationIgnored private var pending: WatchContext?
    private let defaults: UserDefaults
    private let session: WCSession?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: Self.enabledKey)
        session = WCSession.isSupported() ? .default : nil
        super.init()
        session?.delegate = self
        session?.activate()
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        defaults.set(enabled, forKey: Self.enabledKey)
        send(enabled ? summaryContext : .cleared)
    }

    func update(_ readings: [Reading]) {
        self.readings = readings
        guard isEnabled else { return }
        send(summaryContext)
    }

    func resend() {
        guard isEnabled else { return }
        send(summaryContext)
    }

    func reset() {
        readings = []
        defaults.removeObject(forKey: Self.enabledKey)
        isEnabled = false
        send(.cleared)
    }

    private var summaryContext: WatchContext {
        guard let latest = readings.first else { return .cleared }
        let unit = DisplayUnit(rawValue: defaults.string(forKey: DisplayUnit.storageKey) ?? "") ?? .localeDefault
        return .summary(WatchSummary(
            kilograms: latest.weight.converted(to: .kilograms).value,
            date: latest.capturedAt,
            previousKilograms: readings.dropFirst().first?.weight.converted(to: .kilograms).value,
            unit: WatchUnit(rawValue: unit.rawValue) ?? .kilogram
        ))
    }

    private func send(_ context: WatchContext) {
        guard let session else { return }
        guard session.activationState == .activated else {
            pending = context
            return
        }
        pending = nil
        try? session.updateApplicationContext(context.dictionary)
    }
}

extension WatchSync: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        Task { @MainActor in
            if let pending { send(pending) }
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
