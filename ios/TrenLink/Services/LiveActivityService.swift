import Foundation
import ActivityKit
import Observation
import TrenLinkCore

public enum LiveActivityRunState: String, Sendable {
    case inactive
    case active
    case stopped
    case disabledBySystem
}

@Observable
@MainActor
public final class LiveActivityService {
    public var state: LiveActivityRunState = .inactive
    public private(set) var lastErrorMessage: String? = nil
    private var currentActivity: Activity<TrenLinkActivityAttributes>?

    public var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    public init() {
        refreshAuthorizationStatus()
    }

    public func statusText(for language: PALanguage) -> String {
        let s = language.strings
        if let lastErrorMessage {
            return "\(s.liveActivityErrorPrefix): \(lastErrorMessage)"
        }
        switch state {
        case .active:
            return s.liveActivityActive
        case .inactive:
            return s.liveActivityInactive
        case .stopped:
            return s.liveActivityStopped
        case .disabledBySystem:
            return s.liveActivityDisabledInSettings
        }
    }

    public func refreshAuthorizationStatus() {
        lastErrorMessage = nil
        guard areActivitiesEnabled else {
            state = .disabledBySystem
            return
        }
        if let existing = currentActivity ?? Activity<TrenLinkActivityAttributes>.activities.first,
           existing.activityState == .active {
            currentActivity = existing
            state = .active
        } else {
            currentActivity = nil
            if state != .stopped {
                state = .inactive
            }
        }
    }

    public func publishAVE(
        progress: AVEProgress,
        announcement: String?,
        liveStatusText: String? = nil,
        language: PALanguage,
        referenceDate: Date = Date(),
        alertTitle: String? = nil,
        alertBody: String? = nil
    ) {
        guard let next = progress.nextStop,
              let last = AVEEnRutaData.stops.last else {
            stop()
            return
        }
        let s = language.strings
        let minutesToNext = progress.minutesToNext ?? 0
        let displayAnnouncement: String
        if let announcement, !announcement.isEmpty {
            displayAnnouncement = announcement
        } else if let liveStatusText, !liveStatusText.isEmpty {
            displayAnnouncement = liveStatusText
        } else {
            displayAnnouncement = ""
        }
        let contentState = TrenLinkActivityAttributes.ContentState(
            title: next.name,
            summary: s.liveActivitySummary(
                minutesToNext: minutesToNext,
                stopName: next.name,
                arrivalTime: progress.timeAt(last, relativeTo: referenceDate)
            ),
            announcement: displayAnnouncement,
            compactText: s.compactMinutes(minutesToNext),
            headerSubtitle: s.liveActivityHeaderSubtitle,
            delayLabel: s.delayBadge(minutes: progress.delay),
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
        lastErrorMessage = nil
        let active = currentActivity ?? Activity<TrenLinkActivityAttributes>.activities.first
        guard let existing = active else {
            state = areActivitiesEnabled ? .inactive : .disabledBySystem
            return
        }
        Task {
            await existing.end(nil, dismissalPolicy: .immediate)
        }
        currentActivity = nil
        state = areActivitiesEnabled ? .stopped : .disabledBySystem
    }

    private func apply(
        _ contentState: TrenLinkActivityAttributes.ContentState,
        alertConfiguration: AlertConfiguration?
    ) {
        guard areActivitiesEnabled else {
            state = .disabledBySystem
            return
        }
        lastErrorMessage = nil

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
            return
        }

        do {
            currentActivity = try Activity.request(
                attributes: TrenLinkActivityAttributes(),
                content: .init(state: contentState, staleDate: nil),
                pushType: nil
            )
            state = .active
        } catch {
            state = .inactive
            lastErrorMessage = error.localizedDescription
        }
    }
}
