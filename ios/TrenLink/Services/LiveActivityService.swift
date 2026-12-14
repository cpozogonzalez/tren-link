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
