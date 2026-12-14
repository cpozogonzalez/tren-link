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
            if case .trainState(let state) = enRuta.liveStatusBanner {
                enRuta.liveStatusBanner = .trainState(state)
            }
            publishCurrentLiveActivity()
        }
    }

    public var strings: AppStrings {
        selectedLanguage.strings
    }

    /// Received Pico 2 W / Interventor announcements for MZA · En ruta (max 20, matching `Announcements.kt`).
    public var enRutaMessages: [PicoDecodedNotice] = []

    /// Latest live Train Status telemetry received via BLE `TL\x02\x05`.
    public var trainStatus: TrainStatus? = nil

    public let enRuta = AVEEnRutaStore()
    public let bleCentral = BLECentralService()
    public let liveActivity = LiveActivityService()
    public let notifications = NotificationService()

    private var lastStatusSeq: Int = -1

    public var enRutaCaptions: [String] {
        enRutaMessages.compactMap { $0.text(for: selectedLanguage) }
    }

    public var latestEnRutaCaption: String? {
        enRutaCaptions.first
    }

    public var liveStatusBannerText: String? {
        enRuta.liveStatusBanner.map { strings.liveStatusBannerLabel($0) }
    }

    public init() {
        let savedCode = UserDefaults.standard.string(forKey: languageKey)
        if let savedCode, let savedLang = PALanguage(rawValue: savedCode) {
            self.selectedLanguage = savedLang
        } else {
            self.selectedLanguage = PALanguage.fromDeviceLocale()
        }

        enRuta.onSyncLiveActivity = { [weak self] in
            self?.publishCurrentLiveActivity()
        }

        bleCentral.onPicoPAReceived = { [weak self] notice in
            self?.handlePicoNotice(notice)
        }

        bleCentral.onTrainStatusReceived = { [weak self] status in
            self?.handleTrainStatus(status)
        }
    }

    /// Applies a real `TL\x02\x05` Train Status telemetry frame from BLE,
    /// mirroring `Announcements.receiveStatus` and `MainActivity.kt` in `android/enruta/`.
    public func handleTrainStatus(_ next: TrainStatus) {
        if next.seq == lastStatusSeq && trainStatus == next { return }
        let prevState = trainStatus?.state
        lastStatusSeq = next.seq
        trainStatus = next

        enRuta.liveSpeedOverrideKmh = next.speedKmh
        enRuta.liveStatusBanner = .trainState(next.state)
        enRuta.delay = next.delayMinutes
        if let syncedMinute = AVEEnRutaData.minuteForNextStopIndex(
            Int(next.nextStopIndex),
            delay: next.delayMinutes
        ) {
            enRuta.minute = syncedMinute
        }

        let shouldNotifyStop = (prevState != next.state)
            && (next.state == .parado || next.state == .detenidoIncidencia)
        if shouldNotifyStop {
            let title = strings.trainStatusAlertTitle
            let detail = strings.trainStatusNotificationDetail(next)
            publishCurrentLiveActivity(alertTitle: title, alertBody: detail)
            notifications.postAVEAlert(
                id: statusNotificationID(for: next),
                title: title,
                subtitle: strings.notificationDefaultSubtitle,
                text: detail
            )
        } else {
            publishCurrentLiveActivity()
        }
    }

    public func handlePicoNotice(_ notice: PicoDecodedNotice) {
        let lastPersisted = UserDefaults.standard.object(forKey: lastPicoIdKey) as? NSNumber
        let isRepeat = enRutaMessages.contains(where: { $0.id == notice.id })
            || lastPersisted?.uint32Value == notice.id
        guard !isRepeat else { return }

        recordNotice(notice)
        applyPAEffect(from: notice)

        if let text = notice.text(for: selectedLanguage) {
            let title = strings.notificationTitle(language: selectedLanguage)
            publishCurrentLiveActivity(alertTitle: title, alertBody: text)
            notifications.postAVEAlert(
                id: notice.id,
                title: title,
                subtitle: strings.notificationDefaultSubtitle,
                text: text
            )
        } else {
            publishCurrentLiveActivity()
        }
    }

    private func applyPAEffect(from notice: PicoDecodedNotice) {
        guard let esText = notice.translations["es"] else { return }
        let effect = PAAnnouncementSyncParser.parseSpanishNotice(esText)
        if let delayOverride = effect.delayOverride {
            enRuta.delay = delayOverride
        }
        if effect.stoppedByConductor {
            enRuta.liveSpeedOverrideKmh = 0
            enRuta.liveStatusBanner = .stoppedByConductor
        } else if effect.resumed {
            enRuta.liveSpeedOverrideKmh = nil
            enRuta.liveStatusBanner = .running
            if effect.clearDelay {
                enRuta.delay = 0
            }
        }
    }

    private func recordNotice(_ notice: PicoDecodedNotice) {
        enRutaMessages.insert(notice, at: 0)
        if enRutaMessages.count > 20 {
            enRutaMessages.removeLast(enRutaMessages.count - 20)
        }
        UserDefaults.standard.set(NSNumber(value: notice.id), forKey: lastPicoIdKey)
    }

    private func statusNotificationID(for status: TrainStatus) -> UInt32 {
        UInt32(0x5400_0000 | (status.seq & 0xFFFF))
    }

    private func publishCurrentLiveActivity(alertTitle: String? = nil, alertBody: String? = nil) {
        guard enRuta.liveEnabled, enRuta.progress.nextStop != nil else {
            liveActivity.stop()
            return
        }
        let statusLine: String? = trainStatus.map { ts in
            strings.trainStatusNotificationDetail(ts)
        }
        liveActivity.publishAVE(
            progress: enRuta.progress,
            announcement: latestEnRutaCaption,
            liveStatusText: statusLine,
            language: selectedLanguage,
            alertTitle: alertTitle,
            alertBody: alertBody
        )
    }
}
