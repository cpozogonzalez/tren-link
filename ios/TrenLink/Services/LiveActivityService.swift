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

    public init() {}

    public func startOrUpdate(
        telemetry: OnboardTelemetryPayload,
        latestPA: PAAnnouncement?,
        language: AppLanguage,
        viaBLE: Bool,
        platformAlert: String = ""
    ) {
        let authInfo = ActivityAuthorizationInfo()
        guard authInfo.areActivitiesEnabled else {
            state = .disabledBySystem
            statusMessage = "Enable 'Live Activities' in Settings > TrenLink"
            return
        }

        let line = MadridCatalog.line(for: telemetry.lineCode)
        let paSubtitle: String = {
            guard let latestPA, latestPA.urgency != .info || viaBLE else { return "" }
            return latestPA.text(for: language)
        }()

        let contentState = TrenLinkActivityAttributes.ContentState(
            nextStopName: telemetry.nextStopName,
            etaMinutes: telemetry.nextStopEtaMinutes,
            speedKmh: telemetry.speedKmh,
            ltvActive: telemetry.ltv.isActive,
            ltvLimitKmh: telemetry.ltv.limitKmh,
            ltvReason: telemetry.ltv.reason,
            delayMinutes: telemetry.delayMinutes,
            doorsSide: telemetry.services.doorsSide,
            viaBLE: viaBLE,
            inTunnel: telemetry.inTunnel,
            latestPASubtitle: paSubtitle,
            platformAlert: platformAlert
        )

        if let existing = currentActivity,
           existing.attributes.trainNumber == telemetry.trainNumber,
           existing.activityState == .active {
            Task {
                await existing.update(.init(state: contentState, staleDate: nil))
            }
            state = .active
            statusMessage = "Updated on Lock Screen"
            return
        }

        if let existing = currentActivity {
            Task {
                await existing.end(nil, dismissalPolicy: .immediate)
            }
        }

        let attributes = TrenLinkActivityAttributes(
            lineCode: line.code,
            lineHexColor: line.hexColor,
            usesDarkText: line.usesDarkText,
            trainNumber: telemetry.trainNumber,
            destination: telemetry.destination,
            serviceTitle: telemetry.serviceMode == .cercanias ? "Cercanías Madrid" : "AVE S-103 Series"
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
        guard let existing = currentActivity else {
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
