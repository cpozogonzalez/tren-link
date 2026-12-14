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

    public func statusLabel(for language: PALanguage) -> String {
        let s = language.strings
        switch authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return s.notificationsAuthorized
        case .notDetermined:
            return s.notificationsPending
        case .denied:
            return s.notificationsDisabledInSettings
        @unknown default:
            return s.notificationsPending
        }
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

    public func isAllowed() async -> Bool {
        await refreshStatus()
        return isAuthorized
    }

    public func postAVEAlert(
        id: UInt32,
        title: String,
        subtitle: String = "AVE 02076 · Madrid → Granada",
        text: String,
        delaySeconds: TimeInterval = 0
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.subtitle = subtitle
        content.body = text
        content.sound = .default
        content.interruptionLevel = .active

        let trigger: UNNotificationTrigger?
        if delaySeconds > 0 {
            trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: max(1, delaySeconds),
                repeats: false
            )
        } else {
            trigger = nil
        }

        let request = UNNotificationRequest(
            identifier: "\(aveIdentifierPrefix)\(id)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }

    public func cancelPendingAlert(id: UInt32) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["\(aveIdentifierPrefix)\(id)"]
        )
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
        center.getPendingNotificationRequests { [aveIdentifierPrefix] pending in
            let ids = pending
                .map(\.identifier)
                .filter { $0.hasPrefix(aveIdentifierPrefix) }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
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
