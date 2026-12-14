import Foundation
import Observation
import UIKit
import TrenLinkCore

public enum SimulationFeedback: Equatable, Sendable {
    case lockPhoneNow
    case deliveredLockScreen(AVESimulationScenario)
    case sent(AVESimulationScenario, Int)
    case trainStatusSent(TrainStatus)
    case storyRunning
    case storyStep(Int, Int, AVESimulationScenario)
    case storyFinished(Int)
    case historyReset
}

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

    /// Received or simulated Pico 2 W announcements for MZA · En ruta (max 20, matching `Announcements.kt`).
    public var enRutaMessages: [PicoDecodedNotice] = []

    /// Latest live Train Status telemetry received via BLE `TL\x02\x05` or Simulation Center.
    public var trainStatus: TrainStatus? = nil

    /// Simulation Center & App Store review demo controls.
    public var showSimulationsSheet: Bool = false
    public var lockScreenDelayEnabled: Bool = false
    public var pendingCountdownSeconds: Int = 0
    public var pendingScenario: AVESimulationScenario? = nil
    public var pendingStatusPreset: AVESimulatedTrainStatusPreset? = nil
    public var isAutoDemoRunning: Bool = false
    public var autoDemoProgress: (current: Int, total: Int, scenario: AVESimulationScenario)? = nil
    public var lastSimulationFeedback: SimulationFeedback? = nil

    public var pendingCountdownTitle: String? {
        if let pendingScenario {
            return pendingScenario.title(for: selectedLanguage)
        }
        if let pendingStatusPreset {
            return pendingStatusPreset.title(for: selectedLanguage)
        }
        return nil
    }

    public var autoDemoStepText: String? {
        guard let progress = autoDemoProgress else { return nil }
        return strings.guidedStoryStep(
            current: progress.current,
            total: progress.total,
            title: progress.scenario.title(for: selectedLanguage)
        )
    }

    public var lastSimulationFeedbackText: String? {
        guard let lastSimulationFeedback else { return nil }
        switch lastSimulationFeedback {
        case .lockPhoneNow:
            return strings.feedbackLockPhoneNow
        case .deliveredLockScreen(let scenario):
            return strings.feedbackDeliveredLockScreen(title: scenario.title(for: selectedLanguage))
        case .sent(let scenario, let frames):
            return strings.feedbackSent(title: scenario.title(for: selectedLanguage), frames: frames)
        case .trainStatusSent(let status):
            return strings.feedbackTrainStatusSent(status: status)
        case .storyRunning:
            return strings.feedbackStoryRunning
        case .storyStep(let current, let total, let scenario):
            return strings.feedbackStoryStep(current: current, total: total, title: scenario.title(for: selectedLanguage))
        case .storyFinished(let count):
            return strings.feedbackStoryFinished(count: count)
        case .historyReset:
            return strings.feedbackHistoryReset
        }
    }

    public let enRuta = AVEEnRutaStore()
    public let bleCentral = BLECentralService()
    public let liveActivity = LiveActivityService()
    public let notifications = NotificationService()

    private var countdownTask: Task<Void, Never>?
    private var pendingScheduledNoticeID: UInt32?
    private var autoDemoTask: Task<Void, Never>?
    private var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid
    private var lastStatusSeq: Int = -1
    private var simulatedStatusSeq: Int = 1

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

    /// Applies a `TL\x02\x05` Train Status telemetry frame from BLE or simulated telemetry,
    /// mirroring `Announcements.receiveStatus` and `MainActivity.kt` in `android/enruta/`.
    public func handleTrainStatus(_ next: TrainStatus, forceNotify: Bool = false) {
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

        let stopped = next.state == .parado
            || next.state == .detenidoIncidencia
            || next.state == .enEstacion
            || next.speedKmh == 0
        if stopped {
            enRuta.pauseSimulation()
        } else if enRuta.progress.nextStop != nil {
            enRuta.startAcceleratedSimulation()
        }

        let shouldNotifyStop = (prevState != next.state)
            && (next.state == .parado || next.state == .detenidoIncidencia)
        if shouldNotifyStop || forceNotify {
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

    /// Runs a single scenario through the real Pico 2 W BLE v2 frame encoder/decoder (`TL6` zlib + CRC32).
    public func runSimulation(_ scenario: AVESimulationScenario) {
        stopAutoDemoStory()
        cancelPendingSimulation()
        enRuta.pauseSimulation()
        enRuta.liveEnabled = true
        enRuta.liveSpeedOverrideKmh = nil
        enRuta.liveStatusBanner = nil

        requestNotificationPermissionIfNeeded()

        let nonce = UInt64(Date().timeIntervalSince1970 * 1_000_000_000)
        let frames = AVESimulationCatalog.encodeSimulatedPicoFrames(for: scenario, nonce: nonce)
        guard let notice = AVESimulationCatalog.decodeSimulatedPicoFrames(frames) else { return }

        let text = notice.text(for: selectedLanguage) ?? scenario.text(for: selectedLanguage)
        let alertTitle = strings.notificationTitle(language: selectedLanguage)

        if lockScreenDelayEnabled {
            publishCurrentLiveActivity()
            notifications.postAVEAlert(
                id: notice.id,
                title: alertTitle,
                subtitle: scenario.category.title(for: selectedLanguage),
                text: text,
                delaySeconds: 5
            )
            pendingScheduledNoticeID = notice.id
            pendingScenario = scenario
            pendingStatusPreset = nil
            pendingCountdownSeconds = 5
            lastSimulationFeedback = .lockPhoneNow
            beginShortBackgroundWindow()

            countdownTask = Task { @MainActor [weak self] in
                guard let self else { return }
                for remaining in stride(from: 5, through: 1, by: -1) {
                    self.pendingCountdownSeconds = remaining
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                }
                self.pendingCountdownSeconds = 0
                self.pendingScheduledNoticeID = nil
                self.pendingScenario = nil
                self.countdownTask = nil
                self.applySimulatedNotice(
                    notice,
                    scenario: scenario,
                    triggerLocalNotification: false
                )
                self.lastSimulationFeedback = .deliveredLockScreen(scenario)
                self.endShortBackgroundWindow()
            }
        } else {
            applySimulatedNotice(notice, scenario: scenario, triggerLocalNotification: true)
            lastSimulationFeedback = .sent(scenario, frames.count)
        }
    }

    /// Encodes and decodes a `TL\x02\x05` telemetry frame through `PicoV2TrainStatusCodec`
    /// so reviewers can test live speed, delay, tunnel/TSR tags, and stop notifications without hardware.
    public func runTrainStatusSimulation(_ preset: AVESimulatedTrainStatusPreset) {
        stopAutoDemoStory()
        cancelPendingSimulation()
        enRuta.liveEnabled = true

        requestNotificationPermissionIfNeeded()

        simulatedStatusSeq = (simulatedStatusSeq + 1) & 0xFFFF
        let status = TrainStatus(
            seq: simulatedStatusSeq,
            state: preset.state,
            speedKmh: preset.speedKmh,
            delayMinutes: preset.delayMinutes,
            flags: preset.flags,
            nextStopIndex: preset.nextStopIndex
        )
        let encoded = PicoV2TrainStatusCodec.encode(status, includeCompanyID: true)
        guard let decoded = PicoV2TrainStatusCodec.decode(manufacturerData: encoded) else { return }

        if lockScreenDelayEnabled {
            publishCurrentLiveActivity()
            let notifID = statusNotificationID(for: decoded)
            notifications.postAVEAlert(
                id: notifID,
                title: strings.trainStatusAlertTitle,
                subtitle: strings.notificationDefaultSubtitle,
                text: strings.trainStatusNotificationDetail(decoded),
                delaySeconds: 5
            )
            pendingScheduledNoticeID = notifID
            pendingScenario = nil
            pendingStatusPreset = preset
            pendingCountdownSeconds = 5
            lastSimulationFeedback = .lockPhoneNow
            beginShortBackgroundWindow()

            countdownTask = Task { @MainActor [weak self] in
                guard let self else { return }
                for remaining in stride(from: 5, through: 1, by: -1) {
                    self.pendingCountdownSeconds = remaining
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                }
                self.pendingCountdownSeconds = 0
                self.pendingScheduledNoticeID = nil
                self.pendingStatusPreset = nil
                self.countdownTask = nil
                self.handleTrainStatus(decoded, forceNotify: false)
                self.lastSimulationFeedback = .trainStatusSent(decoded)
                self.endShortBackgroundWindow()
            }
        } else {
            handleTrainStatus(decoded, forceNotify: preset.isAlert)
            lastSimulationFeedback = .trainStatusSent(decoded)
        }
    }

    /// Runs a guided 4-step story automatically (ideal for App Store Review & live demos).
    public func startAutoDemoStory() {
        stopAutoDemoStory()
        cancelPendingSimulation()
        enRuta.pauseSimulation()
        enRuta.liveEnabled = true
        enRuta.liveSpeedOverrideKmh = nil
        enRuta.liveStatusBanner = nil

        let steps = AVESimulationCatalog.guidedStory
        guard !steps.isEmpty else { return }

        isAutoDemoRunning = true
        lastSimulationFeedback = .storyRunning
        beginShortBackgroundWindow()

        autoDemoTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if self.notifications.authorizationStatus == .notDetermined {
                _ = await self.notifications.requestPermission()
            }

            let baseNonce = UInt64(Date().timeIntervalSince1970 * 1_000_000_000)
            for (index, scenario) in steps.enumerated() {
                if Task.isCancelled { break }
                self.autoDemoProgress = (index + 1, steps.count, scenario)

                let frames = AVESimulationCatalog.encodeSimulatedPicoFrames(
                    for: scenario,
                    nonce: baseNonce &+ UInt64(index + 1)
                )
                if let notice = AVESimulationCatalog.decodeSimulatedPicoFrames(frames) {
                    self.applySimulatedNotice(
                        notice,
                        scenario: scenario,
                        triggerLocalNotification: true
                    )
                    self.lastSimulationFeedback = .storyStep(index + 1, steps.count, scenario)
                }

                if index < steps.count - 1 {
                    try? await Task.sleep(for: .milliseconds(4500))
                }
            }

            if !Task.isCancelled {
                self.lastSimulationFeedback = .storyFinished(steps.count)
            }
            self.isAutoDemoRunning = false
            self.autoDemoProgress = nil
            self.autoDemoTask = nil
            self.endShortBackgroundWindow()
        }
    }

    public func stopAutoDemoStory() {
        autoDemoTask?.cancel()
        autoDemoTask = nil
        if isAutoDemoRunning {
            isAutoDemoRunning = false
            autoDemoProgress = nil
            endShortBackgroundWindow()
        }
    }

    public func cancelPendingSimulation() {
        countdownTask?.cancel()
        countdownTask = nil
        if let pendingID = pendingScheduledNoticeID {
            notifications.cancelPendingAlert(id: pendingID)
            pendingScheduledNoticeID = nil
        }
        pendingCountdownSeconds = 0
        pendingScenario = nil
        pendingStatusPreset = nil
        endShortBackgroundWindow()
    }

    public func clearLiveTelemetryAndResetJourney() {
        trainStatus = nil
        lastStatusSeq = -1
        enRuta.resetSimulation()
    }

    public func clearSimulatedHistoryAndReset() {
        stopAutoDemoStory()
        cancelPendingSimulation()
        enRutaMessages.removeAll()
        trainStatus = nil
        lastStatusSeq = -1
        UserDefaults.standard.removeObject(forKey: lastPicoIdKey)
        notifications.clearAVEAlerts()
        enRuta.resetSimulation()
        lastSimulationFeedback = .historyReset
    }

    public func refreshPermissions() async {
        await notifications.refreshStatus()
        liveActivity.refreshAuthorizationStatus()
    }

    private func requestNotificationPermissionIfNeeded() {
        Task {
            if notifications.authorizationStatus == .notDetermined {
                _ = await notifications.requestPermission()
            } else {
                await notifications.refreshStatus()
            }
        }
    }

    private func applySimulatedNotice(
        _ notice: PicoDecodedNotice,
        scenario: AVESimulationScenario,
        triggerLocalNotification: Bool
    ) {
        enRuta.minute = scenario.minute
        enRuta.delay = scenario.delay
        enRuta.liveEnabled = true
        recordNotice(notice)
        applyPAEffect(from: notice, preserveSimulationPause: true)

        let text = notice.text(for: selectedLanguage) ?? scenario.text(for: selectedLanguage)
        let title = strings.notificationTitle(language: selectedLanguage)
        publishCurrentLiveActivity(alertTitle: title, alertBody: text)

        if triggerLocalNotification {
            notifications.postAVEAlert(
                id: notice.id,
                title: title,
                subtitle: scenario.category.title(for: selectedLanguage),
                text: text,
                delaySeconds: 0
            )
        }
    }

    private func applyPAEffect(from notice: PicoDecodedNotice, preserveSimulationPause: Bool = false) {
        guard let esText = notice.translations["es"] else { return }
        let effect = PAAnnouncementSyncParser.parseSpanishNotice(esText)
        if let delayOverride = effect.delayOverride {
            enRuta.delay = delayOverride
        }
        if effect.stoppedByConductor {
            enRuta.pauseSimulation()
            enRuta.liveSpeedOverrideKmh = 0
            enRuta.liveStatusBanner = .stoppedByConductor
        } else if effect.resumed {
            enRuta.liveSpeedOverrideKmh = nil
            enRuta.liveStatusBanner = .running
            if effect.clearDelay {
                enRuta.delay = 0
            }
            if !preserveSimulationPause && enRuta.progress.nextStop != nil {
                enRuta.startAcceleratedSimulation()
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

    private func beginShortBackgroundWindow() {
        endShortBackgroundWindow()
        backgroundTaskID = UIApplication.shared.beginBackgroundTask(withName: "TrenLinkSimulation") { [weak self] in
            Task { @MainActor [weak self] in
                self?.endShortBackgroundWindow()
            }
        }
    }

    private func endShortBackgroundWindow() {
        guard backgroundTaskID != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTaskID)
        backgroundTaskID = .invalid
    }
}
