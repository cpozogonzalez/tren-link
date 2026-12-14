import Foundation
import Observation
import TrenLinkCore

@Observable
@MainActor
public final class TrenLinkStore {
    public var serviceMode: ServiceMode = .cercanias {
        didSet {
            refreshDeparturesList()
        }
    }
    public var selectedStation: Station = MadridCatalog.stations[0] {
        didSet {
            refreshDeparturesList()
        }
    }
    public var favoriteStationIds: [String] = ["18000", "18101", "18002", "17000"]
    public var searchQuery: String = ""

    public var departures: [Departure] = []
    public var expectedDeparture: Departure?
    public var activePlatformBeacon: PlatformBeaconPayload?
    public var platformMatchResult: PlatformMatchResult?

    public var onboardTelemetry: OnboardTelemetryPayload = DemoScenarios.solTunnelLTV()
    public var isOnboardBLELive: Bool = false

    public var announcements: [PAAnnouncement] = [
        DemoScenarios.nextStopSolPA(now: Date().timeIntervalSince1970 - 180)
    ]
    public var unreadPACount: Int = 0
    public var activeFloatingPA: PAAnnouncement?

    public var selectedLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(selectedLanguage.rawValue, forKey: "trenlink_pa_language")
            cercanias.onSyncLiveActivity?()
            if enRuta.liveEnabled {
                enRuta.onSyncLiveActivity?()
            }
        }
    }
    public var subtitleFontScale: Double = 1.0
    public var highContrastSubtitles: Bool = false
    public var autoSpeakPA: Bool = false
    public var hapticsEnabled: Bool = true

    public var isTunnelOfflineSimulated: Bool = false
    public let hardwareSupportsAOD: Bool
    public var alwaysOnDisplayEnabled: Bool
    public var liveTrainMarkers: [LiveTrainMarker] = []
    public var stationAlerts: [StationAlert] = []
    public var isLoadingOpenData: Bool = false
    public var openDataStatusText: String = "Ready to sync"
    public var lastOpenDataSync: Date?

    public var picoLiveHistory: [PicoDecodedNotice] = []

    public let cercanias = CercaniasJourneyStore()
    public let enRuta = AVEEnRutaStore()
    public let bleCentral = BLECentralService()
    public let blePeripheral = BLEPeripheralService()
    public let liveActivity = LiveActivityService()
    public let feedback = AccessibilityFeedback()
    private let openDataService = RenfeOpenDataService()

    public var hasActiveBLESignal: Bool {
        bleCentral.connectedBeaconName != nil
            || bleCentral.picoPacketsReceived > 0
            || !bleCentral.discoveredBeacons.filter(\.isTrenLinkService).isEmpty
            || isOnboardBLELive
            || activePlatformBeacon != nil
    }

    public init() {
        let machine = DeviceHardwareInfo.currentMachineIdentifier()
        let detectedAOD = DeviceAlwaysOnDetector.supportsAlwaysOnDisplay(machineIdentifier: machine)
        self.hardwareSupportsAOD = detectedAOD
        self.alwaysOnDisplayEnabled = detectedAOD

        let savedCode = UserDefaults.standard.string(forKey: "trenlink_pa_language")
        let deviceCode = Locale.current.language.languageCode?.identifier ?? "es"
        let resolvedCode = savedCode ?? deviceCode
        self.selectedLanguage = AppLanguage(rawValue: resolvedCode) ?? .es

        let initialDepartures = MadridCatalog.defaultDepartures(for: selectedStation.id, mode: serviceMode)
        self.departures = initialDepartures
        self.expectedDeparture = initialDepartures.first
        self.activePlatformBeacon = DemoScenarios.atochaConfirmed()
        self.platformMatchResult = PlatformMatcher.evaluate(expected: initialDepartures.first, beacon: DemoScenarios.atochaConfirmed())

        wireJourneyStores()
        wireBLECallbacks()
    }

    private func wireJourneyStores() {
        cercanias.onSyncLiveActivity = { [weak self] in
            guard let self else { return }
            let j = self.cercanias
            guard j.screen == .platform || j.screen == .ride else {
                if !self.enRuta.liveEnabled && !self.isOnboardBLELive {
                    self.liveActivity.stop()
                }
                return
            }
            self.liveActivity.startOrUpdateCercanias(
                route: j.route,
                other: j.other,
                screen: j.screen,
                step: j.step,
                tick: j.tick,
                signal: j.signal,
                untilNextMinutes: j.untilNext,
                remainingMinutes: j.remaining,
                delayMinutes: j.delay,
                etaTime: j.eta,
                speedKmh: j.speed,
                limit: j.limit,
                recommendation: j.recommendation,
                announcement: j.announcement(for: self.selectedLanguage)
            )
        }

        enRuta.onSyncLiveActivity = { [weak self] in
            guard let self else { return }
            guard self.enRuta.liveEnabled, self.enRuta.progress.nextStop != nil else {
                if self.cercanias.screen != .platform && self.cercanias.screen != .ride && !self.isOnboardBLELive {
                    self.liveActivity.stop()
                }
                return
            }
            let latestText = self.picoLiveHistory.first?.text(for: self.selectedLanguage)
                ?? self.announcements.first?.text(for: self.selectedLanguage)
            self.liveActivity.startOrUpdateAVE(progress: self.enRuta.progress, latestPA: latestText)
        }
    }

    private func wireBLECallbacks() {
        bleCentral.onPlatformReceived = { [weak self] payload in
            self?.applyPlatformBeacon(payload, fromRealBLE: true)
        }
        bleCentral.onTelemetryReceived = { [weak self] payload in
            self?.applyOnboardTelemetry(payload, fromRealBLE: true)
        }
        bleCentral.onPAReceived = { [weak self] announcement in
            self?.receivePA(announcement, fromRealBLE: true)
        }
        bleCentral.onPicoPAReceived = { [weak self] notice in
            self?.receivePicoNotice(notice)
        }
        bleCentral.onControlEventReceived = { [weak self] event in
            self?.applyRemoteControlEvent(event, fromRealBLE: true)
        }
    }

    public func receivePicoNotice(_ notice: PicoDecodedNotice) {
        if picoLiveHistory.first?.id != notice.id {
            picoLiveHistory.removeAll { $0.id == notice.id }
            picoLiveHistory.insert(notice, at: 0)
            if picoLiveHistory.count > 30 {
                picoLiveHistory.removeLast(picoLiveHistory.count - 30)
            }
        }

        cercanias.receiveLivePico(notice)

        let announcement = notice.toPAAnnouncement()
        receivePA(announcement, fromRealBLE: true)

        if enRuta.liveEnabled {
            enRuta.onSyncLiveActivity?()
        }

        let localizedText = notice.text(for: selectedLanguage)
        let syntheticEvent = RemoteControlEvent(
            displayMode: "pa",
            accentStyle: "purple",
            headline: selectedLanguage.paTitle,
            subheadline: localizedText,
            latestPASubtitle: localizedText,
            sendNotification: true,
            notificationPolicy: "smart",
            notificationTitle: "\(selectedLanguage.paTitle) · TrenLink",
            notificationBody: localizedText,
            urgency: .warning
        )
        if NotificationDecision.shouldPostNotification(
            event: syntheticEvent,
            hasAlwaysOnDisplay: alwaysOnDisplayEnabled,
            isLiveActivityActive: liveActivity.isCurrentlyActive
        ) {
            feedback.postNotification(
                title: "\(selectedLanguage.paTitle) · TrenLink",
                body: localizedText,
                urgency: .warning
            )
        }
    }

    public func ensureLiveActivityStarted() async {
        await feedback.requestNotificationPermission()
        if liveActivity.state != .active {
            liveActivity.startOrUpdate(
                telemetry: onboardTelemetry,
                latestPA: announcements.first,
                language: selectedLanguage,
                viaBLE: hasActiveBLESignal || isTunnelOfflineSimulated
            )
        }
    }

    public func applyRemoteControlEvent(_ event: RemoteControlEvent, fromRealBLE: Bool) {
        isOnboardBLELive = true
        if event.inTunnel && fromRealBLE {
            isTunnelOfflineSimulated = true
        }
        if event.lineCode.uppercased().contains("AVE") {
            serviceMode = .largaDistancia
        } else {
            serviceMode = .cercanias
        }

        // Sync onboard telemetry summary so app tabs stay aligned with the Dynamic Island
        var synced = onboardTelemetry
        synced.speedKmh = event.speedKmh
        synced.inTunnel = event.inTunnel
        synced.ltv = LTVInfo(
            isActive: event.ltvActive,
            limitKmh: event.ltvLimitKmh,
            normalKmh: synced.ltv.normalKmh,
            segmentName: event.headline,
            reason: event.ltvReason,
            estimatedDelayMinutes: event.delayMinutes,
            adifCode: synced.ltv.adifCode
        )
        synced.timestamp = event.timestamp
        onboardTelemetry = synced

        let shouldNotify = NotificationDecision.shouldPostNotification(
            event: event,
            hasAlwaysOnDisplay: alwaysOnDisplayEnabled,
            isLiveActivityActive: liveActivity.isCurrentlyActive
        )

        liveActivity.startOrUpdate(event: event, viaBLE: fromRealBLE || hasActiveBLESignal)

        if shouldNotify {
            let title = event.notificationTitle ?? event.headline
            let body = event.notificationBody ?? event.subheadline
            feedback.postNotification(title: title, body: body, urgency: event.urgency)
        }

        if hapticsEnabled {
            switch event.urgency {
            case .critical:
                feedback.triggerTrackChangeWarning()
            case .warning:
                feedback.triggerPAAlert(urgency: .warning)
            case .info:
                if event.displayMode == "platform" {
                    feedback.triggerPlatformConfirmed()
                }
            }
        }
    }

    public func toggleFavorite(_ stationId: String) {
        if let idx = favoriteStationIds.firstIndex(of: stationId) {
            favoriteStationIds.remove(at: idx)
        } else {
            favoriteStationIds.append(stationId)
        }
    }

    public func selectStation(_ station: Station) {
        selectedStation = station
    }

    public func selectExpectedDeparture(_ departure: Departure) {
        expectedDeparture = departure
        if let beacon = activePlatformBeacon {
            platformMatchResult = PlatformMatcher.evaluate(expected: departure, beacon: beacon)
        }
    }

    public func refreshDeparturesList() {
        var list = MadridCatalog.defaultDepartures(for: selectedStation.id, mode: serviceMode)
        if let beacon = activePlatformBeacon, beacon.stationId == selectedStation.id {
            for idx in list.indices {
                if list[idx].lineCode.caseInsensitiveCompare(beacon.incomingLineCode) == .orderedSame {
                    list[idx].currentPlatform = beacon.platform
                    list[idx].isBLEVerified = true
                    list[idx].source = .ble
                    list[idx].minutesToArrival = max(0, beacon.arrivalSeconds / 60)
                    list[idx].status = beacon.isTrainAtPlatform ? .atPlatform : .incoming
                }
                if let redirect = beacon.expectedTrainRedirectPlatform,
                   let expLine = beacon.expectedTrainLineCode,
                   list[idx].lineCode.caseInsensitiveCompare(expLine) == .orderedSame {
                    list[idx].currentPlatform = redirect
                    list[idx].platformChanged = true
                    list[idx].isBLEVerified = true
                    list[idx].source = .ble
                }
            }
        }
        departures = list
        if let current = expectedDeparture,
           let updated = list.first(where: { $0.id == current.id }) {
            expectedDeparture = updated
        } else {
            expectedDeparture = list.first
        }
        if let beacon = activePlatformBeacon {
            platformMatchResult = PlatformMatcher.evaluate(expected: expectedDeparture, beacon: beacon)
        }
    }

    public func refreshOpenData() async {
        if isTunnelOfflineSimulated {
            openDataStatusText = "Tunnel Mode active · Cellular blocked (operating via BLE)"
            return
        }
        isLoadingOpenData = true
        defer { isLoadingOpenData = false }
        do {
            let snapshot = try await openDataService.fetchMadridLiveSnapshot()
            liveTrainMarkers = snapshot.vehicleMarkers
            if !snapshot.stationAlerts.isEmpty {
                stationAlerts = snapshot.stationAlerts
            }
            for idx in departures.indices {
                if let delayMin = snapshot.delaysByTripId[departures[idx].tripId] {
                    departures[idx].delayMinutes = delayMin
                    if delayMin > 0 && departures[idx].status == .onTime {
                        departures[idx].status = .delayed
                    }
                    if departures[idx].source == .schedule {
                        departures[idx].source = .gtfsRT
                    }
                }
            }
            lastOpenDataSync = snapshot.fetchedAt
            openDataStatusText = "GTFS-RT Live · \(snapshot.vehicleMarkers.count) trains in Madrid"
        } catch {
            openDataStatusText = "Offline or timeout · Showing local / BLE data"
        }
    }

    // MARK: - BLE & Demo M3 Ingestion

    public func applyPlatformBeacon(_ payload: PlatformBeaconPayload, fromRealBLE: Bool) {
        if let station = MadridCatalog.station(id: payload.stationId) {
            selectedStation = station
        }
        activePlatformBeacon = payload
        refreshDeparturesList()
        let result = PlatformMatcher.evaluate(expected: expectedDeparture, beacon: payload)
        platformMatchResult = result

        if hapticsEnabled {
            switch result {
            case .confirmed:
                feedback.triggerPlatformConfirmed()
            case .wrongTrainTrackChange, .wrongTrain:
                feedback.triggerTrackChangeWarning()
            case .informational:
                break
            }
        }

        if liveActivity.state == .active {
            let alertText: String
            switch result {
            case .wrongTrainTrackChange(_, _, _, let expLine, _, let newPlatform, _):
                alertText = "Track change: your \(expLine) now departs from Platform \(newPlatform ?? 0)"
            default:
                alertText = ""
            }
            liveActivity.startOrUpdate(
                telemetry: onboardTelemetry,
                latestPA: announcements.first,
                language: selectedLanguage,
                viaBLE: fromRealBLE || hasActiveBLESignal,
                platformAlert: alertText
            )
        }
    }

    public func applyOnboardTelemetry(_ payload: OnboardTelemetryPayload, fromRealBLE: Bool) {
        onboardTelemetry = payload
        serviceMode = payload.serviceMode
        isOnboardBLELive = true
        if payload.inTunnel && fromRealBLE {
            isTunnelOfflineSimulated = true
        }
        if liveActivity.state == .active {
            liveActivity.startOrUpdate(
                telemetry: payload,
                latestPA: announcements.first,
                language: selectedLanguage,
                viaBLE: true
            )
        }
    }

    public func receivePA(_ announcement: PAAnnouncement, fromRealBLE: Bool) {
        if !announcements.contains(where: { $0.id == announcement.id }) {
            announcements.insert(announcement, at: 0)
        }
        unreadPACount += 1
        activeFloatingPA = announcement

        if hapticsEnabled {
            feedback.triggerPAAlert(urgency: announcement.urgency)
        }
        if autoSpeakPA {
            feedback.speak(announcement.text(for: selectedLanguage), language: selectedLanguage)
        }

        if liveActivity.state == .active {
            if cercanias.screen == .platform || cercanias.screen == .ride {
                cercanias.onSyncLiveActivity?()
            } else if enRuta.liveEnabled {
                enRuta.onSyncLiveActivity?()
            } else {
                liveActivity.startOrUpdate(
                    telemetry: onboardTelemetry,
                    latestPA: announcement,
                    language: selectedLanguage,
                    viaBLE: fromRealBLE || hasActiveBLESignal
                )
            }
        }
    }

    public func dismissFloatingPA() {
        activeFloatingPA = nil
    }

    public func markPAAsRead() {
        unreadPACount = 0
    }

    // MARK: - 1-Tap M3 Scenarios

    public func runScenarioAtochaConfirmed() {
        serviceMode = .cercanias
        selectedStation = MadridCatalog.stations[0]
        if let c4 = MadridCatalog.defaultDepartures(for: "18000", mode: .cercanias).first(where: { $0.lineCode == "C-4a" }) {
            expectedDeparture = c4
        }
        applyPlatformBeacon(DemoScenarios.atochaConfirmed(), fromRealBLE: false)
    }

    public func runScenarioAtochaTrackChange() {
        serviceMode = .cercanias
        selectedStation = MadridCatalog.stations[0]
        if let c4 = MadridCatalog.defaultDepartures(for: "18000", mode: .cercanias).first(where: { $0.lineCode == "C-4a" }) {
            expectedDeparture = c4
        }
        applyPlatformBeacon(DemoScenarios.atochaTrackChange(), fromRealBLE: false)
        receivePA(DemoScenarios.trackChangePA(), fromRealBLE: false)
    }

    public func runScenarioSolTunnelLTV() {
        isTunnelOfflineSimulated = true
        applyOnboardTelemetry(DemoScenarios.solTunnelLTV(), fromRealBLE: false)
        receivePA(DemoScenarios.ltvTunnelPA(), fromRealBLE: false)
    }

    public func runScenarioAVES103() {
        isTunnelOfflineSimulated = false
        applyOnboardTelemetry(DemoScenarios.aveS103Telemetry(), fromRealBLE: false)
        receivePA(DemoScenarios.aveCafePA(), fromRealBLE: false)
    }

    public func updateOnboardSpeed(_ speed: Int, ltvActive: Bool) {
        var updated = onboardTelemetry
        updated.speedKmh = speed
        updated.ltv = LTVInfo(
            isActive: ltvActive,
            limitKmh: updated.ltv.limitKmh,
            normalKmh: updated.ltv.normalKmh,
            segmentName: updated.ltv.segmentName,
            reason: updated.ltv.reason,
            estimatedDelayMinutes: ltvActive ? max(2, updated.ltv.estimatedDelayMinutes) : 0,
            adifCode: updated.ltv.adifCode
        )
        updated.timestamp = Date().timeIntervalSince1970
        applyOnboardTelemetry(updated, fromRealBLE: false)
    }

    public func toggleLiveActivity() {
        if liveActivity.state == .active {
            liveActivity.stop()
        } else {
            liveActivity.startOrUpdate(
                telemetry: onboardTelemetry,
                latestPA: announcements.first,
                language: selectedLanguage,
                viaBLE: hasActiveBLESignal || isTunnelOfflineSimulated
            )
        }
    }
}
