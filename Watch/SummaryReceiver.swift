import Foundation
import Observation
import SomaFuseWatchSync
import WatchConnectivity
import WidgetKit

@Observable
final class SummaryReceiver: NSObject {
    nonisolated enum State: Equatable, Sendable {
        case empty
        case unavailable
        case phoneUnavailable(WatchSummary?)
        case ready(WatchSummary)
    }

    private(set) var state = State.empty {
        didSet { shareLastWeighInDate() }
    }

    override init() {
        super.init()
        #if DEBUG
        if ProcessInfo.processInfo.environment["SOMAFUSE_FAKE_WATCH_SUMMARY"] == "1" {
            state = .ready(WatchSummary(kilograms: 71, date: .now.addingTimeInterval(-2 * 86_400), previousKilograms: 72, unit: .kilogram))
            shareLastWeighInDate()
            return
        }
        #endif
        guard WCSession.isSupported() else {
            state = .phoneUnavailable(nil)
            return
        }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private func shareLastWeighInDate() {
        let date: Date? = switch state {
        case .ready(let summary), .phoneUnavailable(let summary?): summary.date
        default: nil
        }
        if LastWeighIn.store(date, in: LastWeighIn.sharedDefaults) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    nonisolated private static func state(for dictionary: [String: Any], activated: Bool) -> State {
        let state: State = switch WatchContext(dictionary) {
        case .summary(let summary): .ready(summary)
        case .cleared: .empty
        case nil: dictionary.isEmpty ? .empty : .unavailable
        }
        guard !activated else { return state }
        if case .ready(let summary) = state { return .phoneUnavailable(summary) }
        return .phoneUnavailable(nil)
    }
}

extension SummaryReceiver: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        let next = Self.state(for: session.receivedApplicationContext, activated: state == .activated)
        Task { @MainActor in self.state = next }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let next = Self.state(for: applicationContext, activated: true)
        Task { @MainActor in state = next }
    }
}
