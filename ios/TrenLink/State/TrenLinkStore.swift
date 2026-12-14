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
            if cercanias.screen == .platform || cercanias.screen == .ride {
                cercanias.onSyncLiveActivity?()
            } else {
                enRuta.onSyncLiveActivity?()
            }
        }
    }

    /// Received Pico 2 W announcements for MZA · En ruta (max 20, matching `Announcements.kt`).
    public var enRutaMessages: [PicoDecodedNotice] = []
    /// Received Pico 2 W announcements for MZA Cercanías Live PA (max 30, matching `LivePA.kt`).
    public var cercaniasLiveHistory: [PicoDecodedNotice] = []
    /// Whether user is currently viewing `Megafonía en vivo` inside Cercanías.
    public var isViewingCercaniasLivePA: Bool = false {
        didSet {
            if !isViewingCercaniasLivePA {
                notifications.cancelCercaniasLivePA()
            }
        }
    }

    public let enRuta = AVEEnRutaStore()
    public let cercanias = CercaniasJourneyStore()
    public let bleCentral = BLECentralService()
    public let liveActivity = LiveActivityService()
    public let notifications = NotificationService()

    public var enRutaCaptions: [String] {
        enRutaMessages.compactMap { $0.text(for: selectedLanguage) }
    }

    public var latestEnRutaCaption: String? {
        enRutaCaptions.first
    }

    public var cercaniasLiveCaptions: [String] {
        cercaniasLiveHistory.compactMap { $0.text(for: selectedLanguage) }
    }

    public init() {
        let savedCode = UserDefaults.standard.string(forKey: languageKey)
        if let savedCode, let savedLang = PALanguage(rawValue: savedCode) {
            self.selectedLanguage = savedLang
        } else {
            self.selectedLanguage = PALanguage.fromDeviceLocale()
        }

        wireStores()
        wireBLE()
    }

    private func wireStores() {
        enRuta.onSyncLiveActivity = { [weak self] in
            guard let self else { return }
            guard self.cercanias.screen != .platform && self.cercanias.screen != .ride else {
                return
            }
            guard self.enRuta.liveEnabled, self.enRuta.progress.nextStop != nil else {
                self.liveActivity.stop()
                return
            }
            self.liveActivity.publishAVE(
                progress: self.enRuta.progress,
                announcement: self.latestEnRutaCaption
            )
        }

        cercanias.onSyncLiveActivity = { [weak self] in
            guard let self else { return }
            let j = self.cercanias
            guard j.screen == .platform || j.screen == .ride else {
                if self.enRuta.liveEnabled && self.enRuta.progress.nextStop != nil {
                    self.enRuta.onSyncLiveActivity?()
                } else {
                    self.liveActivity.stop()
                }
                return
            }
            let best = j.packet?.best(pmr: j.pmr) ?? j.coach
            self.liveActivity.publishCercanias(
                route: j.route,
                other: j.other,
                screen: j.screen,
                step: j.step,
                tick: j.tick,
                signal: j.signal,
                untilNext: j.untilNext,
                delay: j.delay,
                eta: j.eta,
                speed: j.speed,
                limit: j.limit,
                recommendation: j.recommendation,
                directionText: j.direction(from: j.coach, to: best),
                announcement: j.announcement(for: self.selectedLanguage)
            )
        }
    }

    private func wireBLE() {
        bleCentral.onPicoPAReceived = { [weak self] notice in
            self?.handlePicoNotice(notice)
        }
    }

    public func handlePicoNotice(_ notice: PicoDecodedNotice) {
        let lastPersisted = UserDefaults.standard.object(forKey: lastPicoIdKey) as? NSNumber
        let isRepeatForEnRuta = enRutaMessages.first?.id == notice.id || lastPersisted?.uint32Value == notice.id

        if !isRepeatForEnRuta {
            enRutaMessages.insert(notice, at: 0)
            if enRutaMessages.count > 20 {
                enRutaMessages.removeLast(enRutaMessages.count - 20)
            }
            UserDefaults.standard.set(NSNumber(value: notice.id), forKey: lastPicoIdKey)

            if enRuta.liveEnabled && cercanias.screen != .platform && cercanias.screen != .ride {
                enRuta.onSyncLiveActivity?()
            }

            if !isViewingCercaniasLivePA, let text = notice.text(for: selectedLanguage) {
                let title = "AVE 02076 · \(selectedLanguage.enRutaAlertTitle)"
                notifications.postAVEAlert(id: notice.id, title: title, text: text)
            }
        }

        if cercaniasLiveHistory.first?.id != notice.id {
            cercaniasLiveHistory.insert(notice, at: 0)
            if cercaniasLiveHistory.count > 30 {
                cercaniasLiveHistory.removeLast(cercaniasLiveHistory.count - 30)
            }
            if isViewingCercaniasLivePA, let text = notice.text(for: selectedLanguage) {
                notifications.postCercaniasLivePA(
                    title: "\(selectedLanguage.cercaniasTitle) · TrenLink",
                    text: text
                )
            }
        }
    }
}
