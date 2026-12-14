import Foundation
import Observation
import UserNotifications
import TrenLinkCore

@Observable
@MainActor
public final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    private let aveIdentifierPrefix = "trenlink-ave-pa-"

    public private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    public var isAuthorized: Bool {
        authorizationStatus == .authorized
            || authorizationStatus == .provisional
            || authorizationStatus == .ephemeral
    }

    public override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    public func refreshStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    public func requestPermission() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            await refreshStatus()
            return granted
        } catch {
            await refreshStatus()
            return false
        }
    }

    public func postAVEAlert(
        id: UInt32,
        title: String,
        subtitle: String = "Madrid → Granada · Demo",
        text: String
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.subtitle = subtitle
        content.body = text
        content.sound = .default
        content.interruptionLevel = .active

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

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
