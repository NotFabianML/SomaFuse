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
        didSet { shareLastWeighIn() }
    }

    private(set) var showsWeightOnFace = LastWeighIn.isFaceWeightEnabled(in: LastWeighIn.sharedDefaults)

    func setShowsWeightOnFace(_ enabled: Bool) {
        showsWeightOnFace = enabled
        LastWeighIn.setFaceWeightEnabled(enabled, in: LastWeighIn.sharedDefaults)
        shareLastWeighIn()
    }

    override init() {
        super.init()
        #if DEBUG
        if ProcessInfo.processInfo.environment["SOMAFUSE_FAKE_WATCH_SUMMARY"] == "1" {
            state = .ready(WatchSummary(kilograms: 71, date: .now.addingTimeInterval(-2 * 86_400), previousKilograms: 72, unit: .kilogram))
            shareLastWeighIn()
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

    private func shareLastWeighIn() {
        let summary: WatchSummary? = switch state {
        case .ready(let summary), .phoneUnavailable(let summary?): summary
        default: nil
        }
        let defaults = LastWeighIn.sharedDefaults
        let before = LastWeighIn.faceWeight(in: defaults)
        LastWeighIn.storeFaceWeight(summary, in: defaults)
        let dateChanged = LastWeighIn.store(summary?.date, in: defaults)
        if dateChanged || before != LastWeighIn.faceWeight(in: defaults) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func resetIfCleared(_ cleared: Bool) {
        guard cleared else { return }
        showsWeightOnFace = false
        LastWeighIn.clear(in: LastWeighIn.sharedDefaults)
        WidgetCenter.shared.reloadAllTimelines()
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
        let cleared = WatchContext(session.receivedApplicationContext) == .cleared
        Task { @MainActor in
            self.state = next
            resetIfCleared(cleared)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let next = Self.state(for: applicationContext, activated: true)
        let cleared = WatchContext(applicationContext) == .cleared
        Task { @MainActor in
            state = next
            resetIfCleared(cleared)
        }
    }
}
