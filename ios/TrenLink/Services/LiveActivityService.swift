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
    public var statusMessage: String = "Inactiva"
    private var currentActivity: Activity<TrenLinkActivityAttributes>?

    public init() {
        if let existing = Activity<TrenLinkActivityAttributes>.activities.first {
            currentActivity = existing
            state = .active
            statusMessage = "Live Activity de iOS activa"
        }
    }

    public func publishAVE(progress: AVEProgress, announcement: String?) {
        guard let next = progress.nextStop,
              let last = AVEEnRutaData.stops.last else {
            stop()
            return
        }
        let minutesToNext = progress.minutesToNext ?? 0
        let summary = "\(minutesToNext) min a \(next.name) · Llegada \(progress.timeAt(last))"
        let contentState = TrenLinkActivityAttributes.ContentState(
            mode: "ave_enruta",
            lineCode: "AVE",
            lineHexColor: "#5B064B",
            usesDarkText: false,
            serviceTitle: "AVE Madrid → Granada · Demo",
            title: next.name,
            summary: summary,
            announcement: announcement ?? "",
            compactText: "\(minutesToNext) min",
            speedKmh: progress.speedKmh,
            progress: max(0.02, progress.fraction),
            isSignalLost: false,
            isWarning: progress.delay > 0,
            isPositive: false
        )
        apply(contentState)
    }

    public func publishCercanias(
        route: CercaniasRoute,
        other: CercaniasRoute,
        screen: CercaniasScreen,
        step: Int,
        tick: Int,
        signal: Bool,
        untilNext: Int,
        delay: Int,
        eta: String,
        speed: Int,
        limit: Bool,
        recommendation: String,
        directionText: String,
        announcement: String
    ) {
        guard screen == .platform || screen == .ride else {
            stop()
            return
        }
        let ride = screen == .ride
        let arrived = tick >= route.end
        let next = CercaniasEngine.nextStop(route: route, tick: tick)
        let activeTrack = route.track + (step > 0 ? 1 : 0)

        let title: String
        if !signal {
            title = "TrenLink sin señal"
        } else if !ride {
            title = ["Espera al \(route.line)", "Cambio de vía", "Este es tu tren"][min(step, 2)]
        } else if arrived {
            title = "Has llegado a \(next)"
        } else {
            title = next
        }

        let summary: String
        if !signal {
            summary = "Esperando conexión"
        } else if !ride {
            summary = [
                "Entra el \(other.line) · Tu tren lleva 3 min de retraso",
                "Antes vía \(route.track) · Salida hacia \(route.destination)",
                recommendation
            ][min(step, 2)]
        } else if arrived {
            summary = announcement
        } else if limit {
            summary = "Obras en la vía · 25 km/h · +5 min"
        } else {
            summary = "\(route.stops.last ?? route.destination) · Llegada \(eta) · +\(delay) min"
        }

        let detailText: String
        if !signal {
            detailText = ""
        } else if !ride {
            detailText = step == 2 ? directionText : announcement
        } else {
            detailText = announcement
        }

        let compactText: String
        if !signal {
            compactText = "Sin señal"
        } else if arrived {
            compactText = "Fin"
        } else if ride {
            compactText = "\(untilNext) min"
        } else {
            compactText = "Vía \(activeTrack)"
        }

        let serviceTitle = !signal
            ? "Demo"
            : (ride ? "\(route.line) · \(next) en \(untilNext) min" : "\(route.line) · \(title) · Vía \(activeTrack)")

        let contentState = TrenLinkActivityAttributes.ContentState(
            mode: ride ? "cercanias_ride" : "cercanias_platform",
            lineCode: route.line,
            lineHexColor: route.color,
            usesDarkText: route.usesDarkText,
            serviceTitle: serviceTitle,
            title: title,
            summary: summary,
            announcement: detailText,
            compactText: compactText,
            speedKmh: speed,
            progress: route.end > 0 ? min(1.0, max(0.02, Double(tick) / Double(route.end))) : 0,
            isSignalLost: !signal,
            isWarning: (ride && limit) || (!ride && step < 2),
            isPositive: !ride && step == 2
        )
        apply(contentState)
    }

    public func stop() {
        let active = currentActivity ?? Activity<TrenLinkActivityAttributes>.activities.first
        guard let existing = active else {
            state = .inactive
            statusMessage = "Inactiva"
            return
        }
        Task {
            await existing.end(nil, dismissalPolicy: .immediate)
        }
        currentActivity = nil
        state = .inactive
        statusMessage = "Detenida"
    }

    private func apply(_ contentState: TrenLinkActivityAttributes.ContentState) {
        let authInfo = ActivityAuthorizationInfo()
        guard authInfo.areActivitiesEnabled else {
            state = .disabledBySystem
            statusMessage = "Activa Live Activities en Ajustes > TrenLink"
            return
        }

        if let existing = currentActivity ?? Activity<TrenLinkActivityAttributes>.activities.first,
           existing.activityState == .active {
            currentActivity = existing
            Task {
                await existing.update(.init(state: contentState, staleDate: nil))
            }
            state = .active
            statusMessage = "Live Activity de iOS activa"
            return
        }

        do {
            currentActivity = try Activity.request(
                attributes: TrenLinkActivityAttributes(),
                content: .init(state: contentState, staleDate: nil),
                pushType: nil
            )
            state = .active
            statusMessage = "Live Activity de iOS activa"
        } catch {
            state = .inactive
            statusMessage = "Error Live Activity: \(error.localizedDescription)"
        }
    }
}
