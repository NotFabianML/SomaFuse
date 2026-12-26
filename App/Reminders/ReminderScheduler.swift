import Foundation
import UserNotifications

protocol ReminderScheduler {
    func isAuthorized() async -> Bool
    func requestAuthorization() async -> Bool
    func schedule(weekday: Int, hour: Int, minute: Int) async throws
    func cancel() async
    func hasPendingRequest() async -> Bool
}

struct SystemReminderScheduler: ReminderScheduler {
    private static let identifier = "weekly-weigh-in"
    private let center = UNUserNotificationCenter.current()

    func isAuthorized() async -> Bool {
        await center.notificationSettings().authorizationStatus == .authorized
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert])) ?? false
    }

    func schedule(weekday: Int, hour: Int, minute: Int) async throws {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Time to weigh in")
        content.body = String(localized: "Open SomaFuse when you are ready.")
        content.sound = .default
        let components = DateComponents(hour: hour, minute: minute, weekday: weekday)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        try await center.add(UNNotificationRequest(identifier: Self.identifier, content: content, trigger: trigger))
    }

    func cancel() async {
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
    }

    func hasPendingRequest() async -> Bool {
        await center.pendingNotificationRequests().contains { $0.identifier == Self.identifier }
    }
}

#if DEBUG
final class FakeReminderScheduler: ReminderScheduler {
    static var isRequested: Bool { ProcessInfo.processInfo.environment["SOMAFUSE_FAKE_REMINDERS"] == "1" }

    private var pending = false

    func isAuthorized() async -> Bool { true }
    func requestAuthorization() async -> Bool { true }
    func schedule(weekday: Int, hour: Int, minute: Int) async throws { pending = true }
    func cancel() async { pending = false }
    func hasPendingRequest() async -> Bool { pending }
}
#endif
