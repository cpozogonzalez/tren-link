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
    public var accelerated: Bool = false
    public var showStops: Bool = false
    public var page: AVEPage = .ticket
    public var liveEnabled: Bool = true

    private var simulationTask: Task<Void, Never>?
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
        if progress.nextStop != nil {
            startAcceleratedSimulation()
        } else {
            onSyncLiveActivity?()
        }
    }

    public func toggleAcceleratedSimulation() {
        if accelerated {
            pauseSimulation()
        } else {
            if progress.nextStop == nil {
                minute = 0
                delay = 0
            }
            startAcceleratedSimulation()
        }
    }

    public func pauseSimulation() {
        accelerated = false
        simulationTask?.cancel()
        simulationTask = nil
    }

    public func advanceToNextStop() {
        let next = progress.advance()
        minute = next.minute
        if next.nextStop == nil {
            liveEnabled = false
            pauseSimulation()
        }
        onSyncLiveActivity?()
    }

    public func toggleDelay() {
        let updated = progress.toggleDelay()
        minute = updated.minute
        delay = updated.delay
        onSyncLiveActivity?()
    }

    public func resetSimulation() {
        minute = 0
        delay = 0
        liveSpeedOverrideKmh = nil
        liveStatusBanner = nil
        liveEnabled = false
        pauseSimulation()
        onSyncLiveActivity?()
    }

    public func toggleLiveActivity() {
        guard progress.nextStop != nil else { return }
        liveEnabled.toggle()
        onSyncLiveActivity?()
    }

    public func startAcceleratedSimulation() {
        guard progress.nextStop != nil else { return }
        accelerated = true
        simulationTask?.cancel()
        simulationTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(750))
                guard let self, !Task.isCancelled, self.accelerated else { break }
                let advanced = self.progress.tick()
                self.minute = advanced.minute
                if advanced.nextStop == nil {
                    self.accelerated = false
                    self.liveEnabled = false
                }
                self.onSyncLiveActivity?()
                if !self.accelerated { break }
            }
        }
        onSyncLiveActivity?()
    }
}
