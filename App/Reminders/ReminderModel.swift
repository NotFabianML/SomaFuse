import Foundation
import Observation

@MainActor
@Observable
final class ReminderModel {
    private enum Key {
        static let enabled = "reminderEnabled"
        static let weekday = "reminderWeekday"
        static let minuteOfDay = "reminderMinuteOfDay"
    }

    private(set) var isEnabled: Bool
    private(set) var weekday: Int
    private(set) var minuteOfDay: Int
    private(set) var permissionDenied = false
    private(set) var hasPendingRequest = false

    private let scheduler: ReminderScheduler
    private let defaults: UserDefaults
    private var scheduling: Task<Void, Never>?

    init(scheduler: ReminderScheduler, defaults: UserDefaults = .standard) {
        self.scheduler = scheduler
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: Key.enabled)
        weekday = defaults.object(forKey: Key.weekday) as? Int ?? 2
        minuteOfDay = defaults.object(forKey: Key.minuteOfDay) as? Int ?? 8 * 60
    }

    convenience init() {
        #if DEBUG
        if FakeReminderScheduler.isRequested {
            self.init(scheduler: FakeReminderScheduler())
            return
        }
        #endif
        self.init(scheduler: SystemReminderScheduler())
    }

    func setEnabled(_ enabled: Bool) async {
        guard enabled else {
            persist(enabled: false)
            await scheduler.cancel()
            await refreshPending()
            return
        }
        let authorized = await scheduler.isAuthorized()
        let granted = authorized ? true : await scheduler.requestAuthorization()
        guard granted, await scheduler.isAuthorized() else {
            permissionDenied = true
            return
        }
        permissionDenied = false
        persist(enabled: true)
        await reschedule()
    }

    func setWeekday(_ weekday: Int) async {
        self.weekday = weekday
        defaults.set(weekday, forKey: Key.weekday)
        await reschedule()
    }

    func setMinuteOfDay(_ minuteOfDay: Int) async {
        self.minuteOfDay = minuteOfDay
        defaults.set(minuteOfDay, forKey: Key.minuteOfDay)
        await reschedule()
    }

    func reconcile() async {
        if isEnabled, await !scheduler.isAuthorized() {
            persist(enabled: false)
            permissionDenied = true
            await scheduler.cancel()
        } else if isEnabled {
            permissionDenied = false
        }
        await reschedule()
    }

    func reset() async {
        for key in [Key.enabled, Key.weekday, Key.minuteOfDay] { defaults.removeObject(forKey: key) }
        isEnabled = false
        weekday = 2
        minuteOfDay = 8 * 60
        permissionDenied = false
        await scheduler.cancel()
        await refreshPending()
    }

    private func reschedule() async {
        scheduling?.cancel()
        let task = Task { [weekday, minuteOfDay] in
            if isEnabled {
                try? await scheduler.schedule(weekday: weekday, hour: minuteOfDay / 60, minute: minuteOfDay % 60)
                if !isEnabled, !Task.isCancelled { await scheduler.cancel() }
            }
            await refreshPending()
        }
        scheduling = task
        await task.value
    }

    private func persist(enabled: Bool) {
        isEnabled = enabled
        defaults.set(enabled, forKey: Key.enabled)
    }

    private func refreshPending() async {
        hasPendingRequest = await scheduler.hasPendingRequest()
    }
}
