import Foundation
import Observation
import TrenLinkCore

public enum AVEPage: String, Sendable {
    case ticket
    case route
}

@Observable
@MainActor
public final class AVEEnRutaStore {
    public var minute: Int = 0
    public var delay: Int = 0
    public var liveSpeedOverrideKmh: Int? = nil
    public var liveStatusBanner: AVELiveStatusBanner? = nil
    public var showStops: Bool = true
    public var page: AVEPage = .ticket
    public var liveEnabled: Bool = true

    public var onSyncLiveActivity: (() -> Void)?

    public init() {}

    public var progress: AVEProgress {
        AVEProgress(
            minute: minute,
            delay: delay,
            liveSpeedOverrideKmh: liveSpeedOverrideKmh
        )
    }

    public func followFromTicket() {
        page = .route
        liveEnabled = true
        onSyncLiveActivity?()
    }
}
