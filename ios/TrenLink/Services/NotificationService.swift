import Foundation
import UserNotifications

@MainActor
public final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    private let aveIdentifierPrefix = "trenlink-ave-pa-"
    private let livePAIdentifier = "trenlink-cercanias-livepa"

    public override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    public func requestPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    public func isAllowed() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional
    }

    public func postAVEAlert(id: UInt32, title: String, text: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.subtitle = "Madrid → Granada · Demo"
        content.body = text
        content.sound = .default
        content.interruptionLevel = .timeSensitive

        let request = UNNotificationRequest(
            identifier: "\(aveIdentifierPrefix)\(id)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    public func clearAVEAlerts() {
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { [aveIdentifierPrefix] delivered in
            let ids = delivered
                .map(\.request.identifier)
                .filter { $0.hasPrefix(aveIdentifierPrefix) }
            if !ids.isEmpty {
                center.removeDeliveredNotifications(withIdentifiers: ids)
            }
        }
    }

    public func postCercaniasLivePA(title: String, text: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = text
        content.sound = .default
        content.interruptionLevel = .timeSensitive

        let request = UNNotificationRequest(
            identifier: livePAIdentifier,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    public func cancelCercaniasLivePA() {
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [livePAIdentifier])
        center.removePendingNotificationRequests(withIdentifiers: [livePAIdentifier])
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
