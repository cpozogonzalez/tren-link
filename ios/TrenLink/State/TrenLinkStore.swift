import Foundation
import Observation
import TrenLinkCore

@Observable
@MainActor
public final class TrenLinkStore {
    private let languageKey = "trenlink_pa_language"
    private let lastPicoIdKey = "trenlink_last_pico_id"

    public var selectedLanguage: PALanguage {
        didSet {
            UserDefaults.standard.set(selectedLanguage.rawValue, forKey: languageKey)
            notifications.clearAVEAlerts()
            enRuta.onSyncLiveActivity?()
        }
    }

    /// Received Pico 2 W announcements for MZA · En ruta (max 20, matching `Announcements.kt`).
    public var enRutaMessages: [PicoDecodedNotice] = []

    public let enRuta = AVEEnRutaStore()
    public let bleCentral = BLECentralService()
    public let liveActivity = LiveActivityService()
    public let notifications = NotificationService()

    public var enRutaCaptions: [String] {
        enRutaMessages.compactMap { $0.text(for: selectedLanguage) }
    }

    public var latestEnRutaCaption: String? {
        enRutaCaptions.first
    }

    public init() {
        let savedCode = UserDefaults.standard.string(forKey: languageKey)
        if let savedCode, let savedLang = PALanguage(rawValue: savedCode) {
            self.selectedLanguage = savedLang
        } else {
            self.selectedLanguage = PALanguage.fromDeviceLocale()
        }

        enRuta.onSyncLiveActivity = { [weak self] in
            guard let self else { return }
            guard self.enRuta.liveEnabled, self.enRuta.progress.nextStop != nil else {
                self.liveActivity.stop()
                return
            }
            self.liveActivity.publishAVE(
                progress: self.enRuta.progress,
                announcement: self.latestEnRutaCaption
            )
        }

        bleCentral.onPicoPAReceived = { [weak self] notice in
            self?.handlePicoNotice(notice)
        }
    }

    public func handlePicoNotice(_ notice: PicoDecodedNotice) {
        let lastPersisted = UserDefaults.standard.object(forKey: lastPicoIdKey) as? NSNumber
        let isRepeat = enRutaMessages.first?.id == notice.id || lastPersisted?.uint32Value == notice.id
        guard !isRepeat else { return }

        enRutaMessages.insert(notice, at: 0)
        if enRutaMessages.count > 20 {
            enRutaMessages.removeLast(enRutaMessages.count - 20)
        }
        UserDefaults.standard.set(NSNumber(value: notice.id), forKey: lastPicoIdKey)

        enRuta.onSyncLiveActivity?()

        if let text = notice.text(for: selectedLanguage) {
            let title = "AVE 02076 · \(selectedLanguage.enRutaAlertTitle)"
            notifications.postAVEAlert(id: notice.id, title: title, text: text)
        }
    }
}
