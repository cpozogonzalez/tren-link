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
            statusMessage = "Live Update activa"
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
            title: next.name,
            summary: summary,
            announcement: announcement ?? "",
            compactText: "\(minutesToNext) min",
            speedKmh: progress.speedKmh,
            progress: max(0.02, progress.fraction),
            isDelayed: progress.delay > 0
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
