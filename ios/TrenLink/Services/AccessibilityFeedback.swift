import Foundation
import UIKit
import AVFoundation
import UserNotifications
import TrenLinkCore

public enum DeviceHardwareInfo {
    public static func currentMachineIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        return withUnsafePointer(to: &systemInfo.machine) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) { cString in
                String(cString: cString)
            }
        }
    }
}

@MainActor
public final class AccessibilityFeedback: NSObject, UNUserNotificationCenterDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    public var notificationsAuthorized: Bool = false

    public override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    public func requestNotificationPermission() async {
        let center = UNUserNotificationCenter.current()
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            notificationsAuthorized = granted
        } catch {
            notificationsAuthorized = false
        }
    }

    public func postNotification(title: String, body: String, urgency: PAUrgency) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.interruptionLevel = urgency == .critical ? .timeSensitive : .active

        let request = UNNotificationRequest(
            identifier: "trenlink-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    public func triggerPlatformConfirmed() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    public func triggerTrackChangeWarning() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.error)

        Task {
            try? await Task.sleep(for: .milliseconds(220))
            let impact = UIImpactFeedbackGenerator(style: .heavy)
            impact.impactOccurred()
        }
    }

    public func triggerPAAlert(urgency: PAUrgency) {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        switch urgency {
        case .critical:
            generator.notificationOccurred(.error)
        case .warning:
            generator.notificationOccurred(.warning)
        case .info:
            let impact = UIImpactFeedbackGenerator(style: .medium)
            impact.impactOccurred()
        }
    }

    public func speak(_ text: String, language: AppLanguage) {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language.bcp47Code)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.96
        synthesizer.speak(utterance)
    }

    public func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }
}
