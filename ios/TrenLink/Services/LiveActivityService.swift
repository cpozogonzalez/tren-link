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

    public var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    public init() {
        refreshAuthorizationStatus()
    }

    public func refreshAuthorizationStatus() {
        guard areActivitiesEnabled else {
            state = .disabledBySystem
            statusMessage = "Activa Live Activities en Ajustes > TrenLink"
            return
        }
        if let existing = currentActivity ?? Activity<TrenLinkActivityAttributes>.activities.first,
           existing.activityState == .active {
            currentActivity = existing
            state = .active
            statusMessage = "Live Update activa"
        } else {
            currentActivity = nil
            state = .inactive
            statusMessage = "Inactiva"
        }
    }

    public func publishAVE(
        progress: AVEProgress,
        announcement: String?,
        alertTitle: String? = nil,
        alertBody: String? = nil
    ) {
        guard let next = progress.nextStop,
              let last = AVEEnRutaData.stops.last else {
            stop()
            return
        }
        let minutesToNext = progress.minutesToNext ?? 0
        let summary = "\(minutesToNext) min a \(next.name) · Llegada \(progress.timeAt(last))"
        let contentState = TrenLinkActivityAttributes.ContentState(
            title: next.name,
            summary: summary,
            announcement: announcement ?? "",
            compactText: "\(minutesToNext) min",
            speedKmh: progress.speedKmh,
            progress: max(0.02, progress.fraction),
            isDelayed: progress.delay > 0
        )
        let alertConfig: AlertConfiguration?
        if let alertTitle, let alertBody, !alertBody.isEmpty {
            alertConfig = AlertConfiguration(
                title: LocalizedStringResource(stringLiteral: alertTitle),
                body: LocalizedStringResource(stringLiteral: alertBody),
                sound: .default
            )
        } else {
            alertConfig = nil
        }
        apply(contentState, alertConfiguration: alertConfig)
    }

    public func stop() {
        let active = currentActivity ?? Activity<TrenLinkActivityAttributes>.activities.first
        guard let existing = active else {
            state = areActivitiesEnabled ? .inactive : .disabledBySystem
            statusMessage = areActivitiesEnabled ? "Inactiva" : "Activa Live Activities en Ajustes > TrenLink"
            return
        }
        Task {
            await existing.end(nil, dismissalPolicy: .immediate)
        }
        currentActivity = nil
        state = areActivitiesEnabled ? .inactive : .disabledBySystem
        statusMessage = areActivitiesEnabled ? "Detenida" : "Activa Live Activities en Ajustes > TrenLink"
    }

    private func apply(
        _ contentState: TrenLinkActivityAttributes.ContentState,
        alertConfiguration: AlertConfiguration?
    ) {
        guard areActivitiesEnabled else {
            state = .disabledBySystem
            statusMessage = "Activa Live Activities en Ajustes > TrenLink"
            return
        }

        if let existing = currentActivity ?? Activity<TrenLinkActivityAttributes>.activities.first,
           existing.activityState == .active {
            currentActivity = existing
            Task {
                await existing.update(
                    .init(state: contentState, staleDate: nil),
                    alertConfiguration: alertConfiguration
                )
            }
            state = .active
            statusMessage = "Live Update activa"
            return
        }

        do {
            currentActivity = try Activity.request(
                attributes: TrenLinkActivityAttributes(),
                content: .init(state: contentState, staleDate: nil),
                pushType: nil
            )
            state = .active
            statusMessage = "Live Update activa"
        } catch {
            state = .inactive
            statusMessage = "Error Live Activity: \(error.localizedDescription)"
        }
    }
}
