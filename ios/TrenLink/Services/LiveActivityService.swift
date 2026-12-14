import Foundation
import ActivityKit
import Observation
import TrenLinkCore

public enum LiveActivityRunState: String, Sendable {
    case inactive
    case active
    case disabledBySystem
}

@Observable
@MainActor
public final class LiveActivityService {
    public var state: LiveActivityRunState = .inactive
    public var statusMessage: String = "Inactive"
    private var currentActivity: Activity<TrenLinkActivityAttributes>?

    public var isCurrentlyActive: Bool {
        Activity<TrenLinkActivityAttributes>.activities.contains(where: { $0.activityState == .active }) || state == .active
    }

    public init() {
        if let existing = Activity<TrenLinkActivityAttributes>.activities.first {
            currentActivity = existing
            state = .active
            statusMessage = "Active on Lock Screen & Dynamic Island"
        }
    }

    public func startOrUpdate(
        telemetry: OnboardTelemetryPayload,
        latestPA: PAAnnouncement?,
        language: AppLanguage,
        viaBLE: Bool,
        platformAlert: String = ""
    ) {
        let line = MadridCatalog.line(for: telemetry.lineCode)
        let paSubtitle: String = {
            guard let latestPA, latestPA.urgency != .info || viaBLE else { return "" }
            return latestPA.text(for: language)
        }()

        let accentStyle: String
        if !platformAlert.isEmpty {
            accentStyle = "red"
        } else if telemetry.ltv.isActive {
            accentStyle = "amber"
        } else {
            accentStyle = "purple"
        }

        let contentState = TrenLinkActivityAttributes.ContentState(
            displayMode: "onboard",
            accentStyle: accentStyle,
            liveLineCode: line.code,
            liveLineHexColor: line.hexColor,
            liveUsesDarkText: line.usesDarkText,
            liveTrainNumber: telemetry.trainNumber,
            liveDestination: telemetry.destination,
            liveServiceTitle: telemetry.serviceMode == .cercanias ? "Cercanías Madrid" : "AVE S-103 Series",
            headline: telemetry.nextStopName,
            subheadline: "In \(telemetry.nextStopEtaMinutes) min · Doors \(telemetry.services.doorsSide)",
            nextStopName: telemetry.nextStopName,
            etaMinutes: telemetry.nextStopEtaMinutes,
            speedKmh: telemetry.speedKmh,
            progress: 0.52,
            ltvActive: telemetry.ltv.isActive,
            ltvLimitKmh: telemetry.ltv.limitKmh,
            ltvReason: telemetry.ltv.reason,
            delayMinutes: telemetry.delayMinutes,
            doorsSide: telemetry.services.doorsSide,
            viaBLE: viaBLE,
            inTunnel: telemetry.inTunnel,
            compactRightText: "\(telemetry.nextStopEtaMinutes)m · \(telemetry.speedKmh)",
            latestPASubtitle: paSubtitle,
            platformAlert: platformAlert
        )

        applyContentState(
            contentState,
            lineCode: line.code,
            lineHexColor: line.hexColor,
            usesDarkText: line.usesDarkText,
            trainNumber: telemetry.trainNumber,
            destination: telemetry.destination,
            serviceTitle: telemetry.serviceMode == .cercanias ? "Cercanías Madrid" : "AVE S-103 Series"
        )
    }

    public func startOrUpdate(event: RemoteControlEvent, viaBLE: Bool) {
        let line = MadridCatalog.line(for: event.lineCode)
        let contentState = TrenLinkActivityAttributes.ContentState(
            displayMode: event.displayMode,
            accentStyle: event.accentStyle,
            liveLineCode: line.code,
            liveLineHexColor: line.hexColor,
            liveUsesDarkText: line.usesDarkText,
            liveTrainNumber: event.trainNumber,
            liveDestination: event.destination,
            liveServiceTitle: event.serviceTitle,
            headline: event.headline,
            subheadline: event.subheadline,
            nextStopName: event.nextStopName,
            etaMinutes: event.etaMinutes,
            speedKmh: event.speedKmh,
            progress: event.progress,
            ltvActive: event.ltvActive,
            ltvLimitKmh: event.ltvLimitKmh,
            ltvReason: event.ltvReason,
            delayMinutes: event.delayMinutes,
            doorsSide: event.doorsSide,
            viaBLE: viaBLE,
            inTunnel: event.inTunnel,
            compactRightText: event.compactRightText,
            latestPASubtitle: event.latestPASubtitle,
            platformAlert: event.platformAlert
        )

        applyContentState(
            contentState,
            lineCode: line.code,
            lineHexColor: line.hexColor,
            usesDarkText: line.usesDarkText,
            trainNumber: event.trainNumber,
            destination: event.destination,
            serviceTitle: event.serviceTitle
        )
    }

    public func startOrUpdateCercanias(
        route: CercaniasRoute,
        other: CercaniasRoute,
        screen: CercaniasScreen,
        step: Int,
        tick: Int,
        signal: Bool,
        untilNextMinutes: Int,
        remainingMinutes: Int,
        delayMinutes: Int,
        etaTime: String,
        speedKmh: Int,
        limit: Bool,
        recommendation: String,
        announcement: String
    ) {
        guard screen == .platform || screen == .ride else { return }
        let ride = screen == .ride
        let arrived = tick >= route.end
        let nextStop = CercaniasEngine.nextStop(route: route, tick: tick)
        let activeTrack = route.track + (step > 0 ? 1 : 0)

        let title: String
        let summary: String
        let accentStyle: String
        let displayMode: String
        let compactRight: String

        if !signal {
            title = "TrenLink sin señal"
            summary = "Esperando conexión BLE"
            accentStyle = "amber"
            displayMode = ride ? "onboard" : "platform"
            compactRight = "Sin señal"
        } else if !ride {
            displayMode = "platform"
            switch step {
            case 0:
                title = "Espera al \(route.line)"
                summary = "Entra el \(other.line) · Tu tren lleva 3 min de retraso"
                accentStyle = "red"
                compactRight = "Vía \(activeTrack) · Espera"
            case 1:
                title = "Cambio de vía · Vía \(activeTrack)"
                summary = "Antes vía \(route.track) · Salida hacia \(route.destination)"
                accentStyle = "red"
                compactRight = "Vía \(activeTrack)!"
            default:
                title = "Este es tu tren · Vía \(activeTrack)"
                summary = recommendation
                accentStyle = "green"
                compactRight = "Vía \(activeTrack) · OK"
            }
        } else {
            displayMode = "onboard"
            if arrived {
                title = "Has llegado a \(nextStop)"
                summary = announcement
                accentStyle = "green"
                compactRight = "Fin"
            } else if limit {
                title = nextStop
                summary = "Obras en la vía · 25 km/h · +\(delayMinutes) min"
                accentStyle = "amber"
                compactRight = "\(untilNextMinutes)m · 25"
            } else {
                title = nextStop
                summary = "\(route.stops.last ?? route.destination) · Llegada \(etaTime) · +\(delayMinutes) min"
                accentStyle = "purple"
                compactRight = "\(untilNextMinutes)m · \(speedKmh)"
            }
        }

        let contentState = TrenLinkActivityAttributes.ContentState(
            displayMode: displayMode,
            accentStyle: accentStyle,
            liveLineCode: route.line,
            liveLineHexColor: route.color,
            liveUsesDarkText: route.usesDarkText,
            liveTrainNumber: route.train,
            liveDestination: route.destination,
            liveServiceTitle: "MZA Cercanías",
            headline: title,
            subheadline: summary,
            nextStopName: nextStop,
            etaMinutes: max(0, untilNextMinutes),
            speedKmh: speedKmh,
            progress: route.end > 0 ? min(1.0, max(0.05, Double(tick) / Double(route.end))) : 0,
            ltvActive: limit && signal,
            ltvLimitKmh: 25,
            ltvReason: limit ? "Obras en la vía" : "",
            delayMinutes: delayMinutes,
            doorsSide: "",
            viaBLE: signal,
            inTunnel: signal,
            compactRightText: compactRight,
            latestPASubtitle: announcement,
            platformAlert: !ride && step == 1 && signal ? "Cambio de vía: salida por la vía \(activeTrack)" : ""
        )

        applyContentState(
            contentState,
            lineCode: route.line,
            lineHexColor: route.color,
            usesDarkText: route.usesDarkText,
            trainNumber: route.train,
            destination: route.destination,
            serviceTitle: "MZA Cercanías"
        )
    }

    public func startOrUpdateAVE(progress: AVEProgress, latestPA: String?) {
        guard let nextStop = progress.nextStop else {
            stop()
            return
        }
        let etaMin = progress.minutesToNext ?? 0
        let remaining = progress.minutesRemaining
        let speed = progress.speedKmh
        let late = progress.delay > 0
        let arrivalClock = progress.timeAt(AVEEnRutaData.stops.last!)
        let subheadline = "\(etaMin) min a \(nextStop.name) · Llegada \(arrivalClock)"

        let contentState = TrenLinkActivityAttributes.ContentState(
            displayMode: "onboard",
            accentStyle: late ? "amber" : "purple",
            liveLineCode: "AVE",
            liveLineHexColor: "#5B064B",
            liveUsesDarkText: false,
            liveTrainNumber: "02076",
            liveDestination: "Madrid → Granada",
            liveServiceTitle: "MZA · En ruta",
            headline: nextStop.name,
            subheadline: subheadline,
            nextStopName: nextStop.name,
            etaMinutes: remaining,
            speedKmh: speed,
            progress: max(0.05, progress.fraction),
            ltvActive: false,
            ltvLimitKmh: 300,
            ltvReason: "",
            delayMinutes: progress.delay,
            doorsSide: "",
            viaBLE: true,
            inTunnel: false,
            compactRightText: "\(etaMin)m · \(speed)",
            latestPASubtitle: latestPA ?? "",
            platformAlert: late ? "Retraso estimado +\(progress.delay) min · Llegada \(arrivalClock)" : ""
        )

        applyContentState(
            contentState,
            lineCode: "AVE",
            lineHexColor: "#5B064B",
            usesDarkText: false,
            trainNumber: "02076",
            destination: "Madrid → Granada",
            serviceTitle: "MZA · En ruta"
        )
    }

    private func applyContentState(
        _ contentState: TrenLinkActivityAttributes.ContentState,
        lineCode: String,
        lineHexColor: String,
        usesDarkText: Bool,
        trainNumber: String,
        destination: String,
        serviceTitle: String
    ) {
        let authInfo = ActivityAuthorizationInfo()
        guard authInfo.areActivitiesEnabled else {
            state = .disabledBySystem
            statusMessage = "Enable 'Live Activities' in Settings > TrenLink"
            return
        }

        if let existing = currentActivity ?? Activity<TrenLinkActivityAttributes>.activities.first,
           existing.activityState == .active {
            currentActivity = existing
            Task {
                await existing.update(.init(state: contentState, staleDate: nil))
            }
            state = .active
            statusMessage = "Updated on Lock Screen & Dynamic Island"
            return
        }

        let attributes = TrenLinkActivityAttributes(
            lineCode: lineCode,
            lineHexColor: lineHexColor,
            usesDarkText: usesDarkText,
            trainNumber: trainNumber,
            destination: destination,
            serviceTitle: serviceTitle
        )

        do {
            currentActivity = try Activity.request(
                attributes: attributes,
                content: .init(state: contentState, staleDate: nil),
                pushType: nil
            )
            state = .active
            statusMessage = "Active on Lock Screen & Dynamic Island"
        } catch {
            state = .inactive
            statusMessage = "Live Activity error: \(error.localizedDescription)"
        }
    }

    public func stop() {
        let active = currentActivity ?? Activity<TrenLinkActivityAttributes>.activities.first
        guard let existing = active else {
            state = .inactive
            statusMessage = "Inactive"
            return
        }
        Task {
            await existing.end(nil, dismissalPolicy: .immediate)
        }
        currentActivity = nil
        state = .inactive
        statusMessage = "Ended"
    }
}
