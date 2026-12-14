import Foundation
import Observation
import UIKit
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
            publishCurrentLiveActivity()
        }
    }

    /// Received or simulated Pico 2 W announcements for MZA · En ruta (max 20, matching `Announcements.kt`).
    public var enRutaMessages: [PicoDecodedNotice] = []

    /// Simulation Center & App Store review demo controls.
    public var showSimulationsSheet: Bool = false
    public var lockScreenDelayEnabled: Bool = false
    public var pendingCountdownSeconds: Int = 0
    public var pendingScenarioTitle: String? = nil
    public var isAutoDemoRunning: Bool = false
    public var autoDemoStepText: String? = nil
    public var lastSimulationFeedback: String? = nil

    public let enRuta = AVEEnRutaStore()
    public let bleCentral = BLECentralService()
    public let liveActivity = LiveActivityService()
    public let notifications = NotificationService()

    private var countdownTask: Task<Void, Never>?
    private var pendingScheduledNoticeID: UInt32?
    private var autoDemoTask: Task<Void, Never>?
    private var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid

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
            self?.publishCurrentLiveActivity()
        }

        bleCentral.onPicoPAReceived = { [weak self] notice in
            self?.handlePicoNotice(notice)
        }
    }

    public func handlePicoNotice(_ notice: PicoDecodedNotice) {
        let lastPersisted = UserDefaults.standard.object(forKey: lastPicoIdKey) as? NSNumber
        let isRepeat = enRutaMessages.first?.id == notice.id || lastPersisted?.uint32Value == notice.id
        guard !isRepeat else { return }

        recordNotice(notice)

        if let text = notice.text(for: selectedLanguage) {
            let title = "AVE 02076 · \(selectedLanguage.enRutaAlertTitle)"
            publishCurrentLiveActivity(alertTitle: title, alertBody: text)
            notifications.postAVEAlert(id: notice.id, title: title, text: text)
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

        Task {
            if notifications.authorizationStatus == .notDetermined {
                _ = await notifications.requestPermission()
            } else {
                await notifications.refreshStatus()
            }
        }

        let nonce = UInt64(Date().timeIntervalSince1970 * 1_000_000_000)
        let frames = AVESimulationCatalog.encodeSimulatedPicoFrames(for: scenario, nonce: nonce)
        guard let notice = AVESimulationCatalog.decodeSimulatedPicoFrames(frames) else { return }

        let text = notice.text(for: selectedLanguage) ?? scenario.text(for: selectedLanguage)
        let alertTitle = "AVE 02076 · \(selectedLanguage.enRutaAlertTitle)"

        if lockScreenDelayEnabled {
            publishCurrentLiveActivity()
            notifications.postAVEAlert(
                id: notice.id,
                title: alertTitle,
                subtitle: scenario.category.rawValue,
                text: text,
                delaySeconds: 5
            )
            pendingScheduledNoticeID = notice.id
            pendingScenarioTitle = scenario.title
            pendingCountdownSeconds = 5
            lastSimulationFeedback = "Bloquea el iPhone ahora: llegará en 5 s"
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
                self.pendingScenarioTitle = nil
                self.countdownTask = nil
                self.applySimulatedNotice(
                    notice,
                    scenario: scenario,
                    triggerLocalNotification: false
                )
                self.lastSimulationFeedback = "Entregado en pantalla bloqueada: \(scenario.title)"
                self.endShortBackgroundWindow()
            }
        } else {
            applySimulatedNotice(notice, scenario: scenario, triggerLocalNotification: true)
            lastSimulationFeedback = "Enviado: \(scenario.title) (\(frames.count) tramas BLE v2)"
        }
    }

    /// Runs a guided 4-step story automatically (ideal for App Store Review & live demos).
    public func startAutoDemoStory() {
        stopAutoDemoStory()
        cancelPendingSimulation()
        enRuta.pauseSimulation()
        enRuta.liveEnabled = true

        let steps = AVESimulationCatalog.guidedStory
        guard !steps.isEmpty else { return }

        isAutoDemoRunning = true
        lastSimulationFeedback = "Secuencia automática en curso…"
        beginShortBackgroundWindow()

        autoDemoTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if self.notifications.authorizationStatus == .notDetermined {
                _ = await self.notifications.requestPermission()
            }

            let baseNonce = UInt64(Date().timeIntervalSince1970 * 1_000_000_000)
            for (index, scenario) in steps.enumerated() {
                if Task.isCancelled { break }
                self.autoDemoStepText = "Hito \(index + 1)/\(steps.count) · \(scenario.title)"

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
                    self.lastSimulationFeedback = "Hito \(index + 1)/\(steps.count): \(scenario.title)"
                }

                if index < steps.count - 1 {
                    try? await Task.sleep(for: .milliseconds(4500))
                }
            }

            if !Task.isCancelled {
                self.lastSimulationFeedback = "Secuencia completa finalizada (\(steps.count) avisos)"
            }
            self.isAutoDemoRunning = false
            self.autoDemoStepText = nil
            self.autoDemoTask = nil
            self.endShortBackgroundWindow()
        }
    }

    public func stopAutoDemoStory() {
        autoDemoTask?.cancel()
        autoDemoTask = nil
        if isAutoDemoRunning {
            isAutoDemoRunning = false
            autoDemoStepText = nil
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
        pendingScenarioTitle = nil
        endShortBackgroundWindow()
    }

    public func clearSimulatedHistoryAndReset() {
        stopAutoDemoStory()
        cancelPendingSimulation()
        enRutaMessages.removeAll()
        UserDefaults.standard.removeObject(forKey: lastPicoIdKey)
        notifications.clearAVEAlerts()
        enRuta.resetSimulation()
        lastSimulationFeedback = "Historial y simulación reiniciados"
    }

    public func refreshPermissions() async {
        await notifications.refreshStatus()
        liveActivity.refreshAuthorizationStatus()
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

        let text = notice.text(for: selectedLanguage) ?? scenario.text(for: selectedLanguage)
        let title = "AVE 02076 · \(selectedLanguage.enRutaAlertTitle)"
        publishCurrentLiveActivity(alertTitle: title, alertBody: text)

        if triggerLocalNotification {
            notifications.postAVEAlert(
                id: notice.id,
                title: title,
                subtitle: scenario.category.rawValue,
                text: text,
                delaySeconds: 0
            )
        }
    }

    private func recordNotice(_ notice: PicoDecodedNotice) {
        enRutaMessages.insert(notice, at: 0)
        if enRutaMessages.count > 20 {
            enRutaMessages.removeLast(enRutaMessages.count - 20)
        }
        UserDefaults.standard.set(NSNumber(value: notice.id), forKey: lastPicoIdKey)
    }

    private func publishCurrentLiveActivity(alertTitle: String? = nil, alertBody: String? = nil) {
        guard enRuta.liveEnabled, enRuta.progress.nextStop != nil else {
            liveActivity.stop()
            return
        }
        liveActivity.publishAVE(
            progress: enRuta.progress,
            announcement: latestEnRutaCaption,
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
