import Foundation
import UserNotifications

/// The last line of defense: local notifications scheduled at the wake
/// deadline (plus two repeats). If iOS kills the app overnight, these still
/// fire; if the in-app wake plays normally, they're cancelled.
final class NotificationFailsafe: Sendable {
    private static let identifiers = ["failsafe-0", "failsafe-1", "failsafe-2"]

    func schedule(at date: Date) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            for (index, identifier) in Self.identifiers.enumerated() {
                let content = UNMutableNotificationContent()
                content.title = "Good morning"
                content.body = "It's time to wake up. (Snorega Nidra fail-safe alarm)"
                content.sound = .defaultCritical
                let fireDate = date.addingTimeInterval(Double(index) * 60)
                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: max(1, fireDate.timeIntervalSinceNow),
                    repeats: false)
                center.add(UNNotificationRequest(
                    identifier: identifier, content: content, trigger: trigger))
            }
        }
    }

    func cancel() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: Self.identifiers)
    }
}
