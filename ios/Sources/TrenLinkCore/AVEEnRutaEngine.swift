import Foundation

/// Models and pure calculation helpers matching `android/enruta/Journey.kt`.
public struct AVEStop: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let minute: Int

    public init(name: String, minute: Int) {
        self.name = name
        self.minute = minute
    }
}

public enum AVELiveStatusBanner: Equatable, Sendable {
    case trainState(TrainState)
    case stoppedByConductor
    case running
}

public struct AVEProgress: Equatable, Sendable {
    public let minute: Int
    public let delay: Int
    public let liveSpeedOverrideKmh: Int?

    public init(minute: Int = 0, delay: Int = 0, liveSpeedOverrideKmh: Int? = nil) {
        self.minute = minute
        self.delay = delay
        self.liveSpeedOverrideKmh = liveSpeedOverrideKmh
    }

    public func effectiveMinute(for stop: AVEStop) -> Int {
        stop.minute + (stop.minute == 0 ? 0 : delay)
    }

    public func timeAt(
        _ stop: AVEStop,
        relativeTo referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        let offsetMinutes = effectiveMinute(for: stop) - minute
        return AVEEnRutaData.clock(
            offsetMinutes: offsetMinutes,
            from: referenceDate,
            calendar: calendar
        )
    }

    public func reached(_ stop: AVEStop) -> Bool {
        minute >= effectiveMinute(for: stop)
    }

    public var nextStop: AVEStop? {
        AVEEnRutaData.stops.first { !reached($0) }
    }

    public var minutesToNext: Int? {
        nextStop.map { effectiveMinute(for: $0) - minute }
    }

    public var minutesRemaining: Int {
        let total = (AVEEnRutaData.stops.last?.minute ?? 0) + delay
        return max(0, total - minute)
    }

    public var fraction: Double {
        let total = Double((AVEEnRutaData.stops.last?.minute ?? 1) + delay)
        return min(1.0, max(0.0, Double(minute) / total))
    }

    public func toggleDelay() -> AVEProgress {
        let newDelay = delay == 0 ? 8 : 0
        return AVEProgress(
            minute: minute == 0 ? 0 : minute + newDelay - delay,
            delay: newDelay,
            liveSpeedOverrideKmh: liveSpeedOverrideKmh
        )
    }

    public var currentLeg: Int {
        let lastReached = AVEEnRutaData.stops.lastIndex(where: reached) ?? 0
        return min(max(0, lastReached), max(0, AVEEnRutaData.stops.count - 2))
    }

    public var legFraction: Double {
        let start = effectiveMinute(for: AVEEnRutaData.stops[currentLeg])
        let end = effectiveMinute(for: AVEEnRutaData.stops[currentLeg + 1])
        guard end > start else { return 0 }
        return min(1.0, max(0.0, Double(minute - start) / Double(end - start)))
    }

    public var speedKmh: Int {
        if let liveSpeedOverrideKmh {
            return liveSpeedOverrideKmh
        }
        guard nextStop != nil else { return 0 }
        let speedFactor = min(1.0, max(0.0, min(legFraction / 0.20, (1.0 - legFraction) / 0.16)))
        let cruiseSegments = [294, 254, 221, 110, 233]
        let cruise = cruiseSegments[currentLeg]
        return Int((speedFactor * Double(cruise - (minute % 7) * 2)).rounded())
    }

    public func tick() -> AVEProgress {
        guard let next = nextStop else { return self }
        return AVEProgress(
            minute: min(minute + 2, effectiveMinute(for: next)),
            delay: delay,
            liveSpeedOverrideKmh: liveSpeedOverrideKmh
        )
    }

    public func advance() -> AVEProgress {
        guard let next = nextStop else { return self }
        return AVEProgress(
            minute: effectiveMinute(for: next),
            delay: delay,
            liveSpeedOverrideKmh: liveSpeedOverrideKmh
        )
    }
}

/// Parses Spanish PA announcements to synchronize live simulation speed, delays, and state
/// identically to `android/enruta/MainActivity.kt`.
public enum PAAnnouncementSyncParser {
    public struct Effect: Equatable, Sendable {
        public let delayOverride: Int?
        public let stoppedByConductor: Bool
        public let resumed: Bool
        public let clearDelay: Bool

        public init(
            delayOverride: Int? = nil,
            stoppedByConductor: Bool = false,
            resumed: Bool = false,
            clearDelay: Bool = false
        ) {
            self.delayOverride = delayOverride
            self.stoppedByConductor = stoppedByConductor
            self.resumed = resumed
            self.clearDelay = clearDelay
        }
    }

    private static let delayRegex = try? NSRegularExpression(pattern: #"(\d{1,3})\s*(?:min|minutos?)"#)
    private static let stoppedRegex = try? NSRegularExpression(pattern: #"\b(parado|detenido|aver[ií]a|transbordo|interrumpid[oa])\b"#)
    private static let resumedRegex = try? NSRegularExpression(pattern: #"\b(reanuda|reanudamos|en marcha|contin[uú]a|sin retraso)\b"#)

    public static func parseSpanishNotice(_ text: String) -> Effect {
        let lower = text.lowercased()
        let range = NSRange(lower.startIndex..<lower.endIndex, in: lower)

        var delayOverride: Int? = nil
        if (lower.contains("retraso") || lower.contains("demora")),
           let match = delayRegex?.firstMatch(in: lower, range: range),
           match.numberOfRanges > 1,
           let captureRange = Range(match.range(at: 1), in: lower),
           let parsed = Int(lower[captureRange]) {
            delayOverride = min(max(0, parsed), 999)
        }

        if stoppedRegex?.firstMatch(in: lower, range: range) != nil {
            return Effect(
                delayOverride: delayOverride,
                stoppedByConductor: true,
                resumed: false,
                clearDelay: false
            )
        }

        if resumedRegex?.firstMatch(in: lower, range: range) != nil {
            return Effect(
                delayOverride: delayOverride,
                stoppedByConductor: false,
                resumed: true,
                clearDelay: lower.contains("sin retraso")
            )
        }

        return Effect(delayOverride: delayOverride)
    }
}

public enum AVEEnRutaData {
    public static let trainNumber = "02076"
    public static let ticketCoach = 5
    public static let ticketSeat = "12A"
    public static let bookingLocator = "7K4M9P"

    public static let stops: [AVEStop] = [
        AVEStop(name: "Madrid-Puerta de Atocha", minute: 0),
        AVEStop(name: "Córdoba", minute: 105),
        AVEStop(name: "Puente Genil-Herrera", minute: 133),
        AVEStop(name: "Antequera-Santa Ana", minute: 149),
        AVEStop(name: "Antequera AV", minute: 161),
        AVEStop(name: "Granada", minute: 214)
    ]

    /// Formats a clock string (`HH:mm`) anchored to the real current wall-clock time so
    /// departure, upcoming stops, remaining minutes, and arrival stay completely coherent.
    public static func clock(
        offsetMinutes: Int,
        from referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        let target = referenceDate.addingTimeInterval(TimeInterval(offsetMinutes * 60))
        let components = calendar.dateComponents([.hour, .minute], from: target)
        return String(format: "%02d:%02d", components.hour ?? 0, components.minute ?? 0)
    }

    /// Computes journey minute positioned at the midpoint of the leg leading into `stops[index]`
    /// for real-time station sync (`TrainStatus.nextStopIndex`), matching `MainActivity.kt`.
    public static func minuteForNextStopIndex(_ index: Int, delay: Int) -> Int? {
        guard index >= 0, index < stops.count else { return nil }
        if index == 0 { return 0 }
        let prevMin = stops[index - 1].minute + (index - 1 == 0 ? 0 : delay)
        let targetMin = stops[index].minute + delay
        let mid = (prevMin + targetMin) / 2
        return min(max(mid, prevMin), targetMin - 1)
    }
}
