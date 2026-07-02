import Foundation
import UserNotifications

protocol NotificationScheduling: Sendable {
    func requestAuthorization() async throws -> Bool
    func scheduleAlertNotification(for event: AlertEvent) async throws
}

struct UserNotificationScheduler: NotificationScheduling {
    func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    func scheduleAlertNotification(for event: AlertEvent) async throws {
        let content = UNMutableNotificationContent()
        content.title = "MacScope Alert"
        content.body = "\(event.metric.rawValue) reached \(event.observedValue.formatted(.number.precision(.fractionLength(2))))"
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: event.id.uuidString,
            content: content,
            trigger: nil
        )

        try await UNUserNotificationCenter.current().add(request)
    }
}
