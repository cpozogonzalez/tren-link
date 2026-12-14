import Foundation

/// Models and pure calculation helpers matching `android/enruta/`
/// (`Journey.kt`, `TrainToilets.kt`, and `TravelDetails.kt`).
public struct AVEStop: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let minute: Int

    public init(name: String, minute: Int) {
        self.name = name
        self.minute = minute
    }
}

public enum AVEToiletStatus: CaseIterable, Equatable, Sendable {
    case available
    case occupied
    case outOfService
    case unknown

    public var label: String {
        switch self {
        case .available: return "Disponible"
        case .occupied: return "Ocupado"
        case .outOfService: return "Fuera de servicio"
        case .unknown: return "Sin datos"
        }
    }

    public var symbol: String {
        switch self {
        case .available: return "✓"
        case .occupied: return "●"
        case .outOfService: return "×"
        case .unknown: return "?"
        }
    }
}

public struct AVEToiletMarkerPoint: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct AVEToilet: Identifiable, Equatable, Sendable {
    public var id: String { "\(coach)-\(index)" }
    public let coach: Int
    public let index: Int
    public let offset: Double
    public let end: String
    public let accessible: Bool

    public init(coach: Int, index: Int, offset: Double, end: String, accessible: Bool = false) {
        self.coach = coach
        self.index = index
        self.offset = offset
        self.end = end
        self.accessible = accessible
    }

    public var position: Double {
        Double(coach) + offset
    }

    public var towardsHigherCoaches: Bool {
        position > AVEEnRutaData.ticketPosition
    }

    public func status(for progress: AVEProgress?) -> AVEToiletStatus {
        guard let progress, progress.nextStop != nil else {
            return .unknown
        }
        switch (progress.minute / 7 + coach + index * 2) % 8 {
        case 0:
            return .outOfService
        case 2, 3, 6:
            return .occupied
        default:
            return .available
        }
    }
}

public struct AVEProgress: Equatable, Sendable {
    public let minute: Int
    public let delay: Int

    public init(minute: Int = 0, delay: Int = 0) {
        self.minute = minute
        self.delay = delay
    }

    public func effectiveMinute(for stop: AVEStop) -> Int {
        stop.minute + (stop.minute == 0 ? 0 : delay)
    }

    public func timeAt(_ stop: AVEStop) -> String {
        AVEEnRutaData.clock(minute: effectiveMinute(for: stop))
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
            delay: newDelay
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
        guard nextStop != nil else { return 0 }
        let speedFactor = min(1.0, max(0.0, min(legFraction / 0.20, (1.0 - legFraction) / 0.16)))
        let cruiseSegments = [294, 254, 221, 110, 233]
        let cruise = cruiseSegments[currentLeg]
        return Int((speedFactor * Double(cruise - (minute % 7) * 2)).rounded())
    }

    public var cafeOccupancy: Int? {
        guard nextStop != nil else { return nil }
        let levels = [1, 2, 3, 2]
        return levels[(minute / 9) % 4]
    }

    public func tick() -> AVEProgress {
        guard let next = nextStop else { return self }
        return AVEProgress(minute: min(minute + 2, effectiveMinute(for: next)), delay: delay)
    }

    public func advance() -> AVEProgress {
        guard let next = nextStop else { return self }
        return AVEProgress(minute: effectiveMinute(for: next), delay: delay)
    }
}

public enum AVEEnRutaData {
    public static let ticketCoach = 5
    public static let ticketSeat = "12A"
    public static let ticketPosition = Double(ticketCoach) + 0.735

    public static let stops: [AVEStop] = [
        AVEStop(name: "Madrid-Puerta de Atocha", minute: 0),
        AVEStop(name: "Córdoba", minute: 105),
        AVEStop(name: "Puente Genil-Herrera", minute: 133),
        AVEStop(name: "Antequera-Santa Ana", minute: 149),
        AVEStop(name: "Antequera AV", minute: 161),
        AVEStop(name: "Granada", minute: 214)
    ]

    public static func clock(minute: Int) -> String {
        let total = 7 * 60 + 20 + minute
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    public static let toilets: [AVEToilet] = [
        AVEToilet(coach: 1, index: 0, offset: 0.32, end: "Entre las dos salas de viajeros"),
        AVEToilet(coach: 2, index: 0, offset: 0.14, end: "Extremo hacia el coche 1"),
        AVEToilet(coach: 2, index: 1, offset: 0.10, end: "Extremo hacia el coche 1"),
        AVEToilet(coach: 3, index: 0, offset: 0.89, end: "Extremo hacia la cafetería"),
        AVEToilet(coach: 3, index: 1, offset: 0.85, end: "Extremo hacia la cafetería"),
        AVEToilet(coach: 5, index: 0, offset: 0.12, end: "Extremo hacia la cafetería", accessible: true),
        AVEToilet(coach: 6, index: 0, offset: 0.145, end: "Extremo hacia el coche 5"),
        AVEToilet(coach: 6, index: 1, offset: 0.104, end: "Extremo hacia el coche 5"),
        AVEToilet(coach: 7, index: 0, offset: 0.90, end: "Extremo hacia el coche 8"),
        AVEToilet(coach: 7, index: 1, offset: 0.86, end: "Extremo hacia el coche 8"),
        AVEToilet(coach: 8, index: 0, offset: 0.71, end: "En la zona de viajeros hacia la cabina")
    ]

    public static let toiletsByCoach: [Int: [AVEToilet]] = Dictionary(grouping: toilets, by: \.coach)

    public static let toiletMarkers: [Int: [AVEToiletMarkerPoint]] = [
        1: [AVEToiletMarkerPoint(x: 0.785, y: 0.682)],
        2: [AVEToiletMarkerPoint(x: 0.785, y: 0.851), AVEToiletMarkerPoint(x: 0.785, y: 0.892)],
        3: [AVEToiletMarkerPoint(x: 0.215, y: 0.110), AVEToiletMarkerPoint(x: 0.215, y: 0.151)],
        5: [AVEToiletMarkerPoint(x: 0.785, y: 0.877)],
        6: [AVEToiletMarkerPoint(x: 0.785, y: 0.857), AVEToiletMarkerPoint(x: 0.785, y: 0.895)],
        7: [AVEToiletMarkerPoint(x: 0.215, y: 0.101), AVEToiletMarkerPoint(x: 0.215, y: 0.139)],
        8: [AVEToiletMarkerPoint(x: 0.215, y: 0.294)]
    ]

    public static func nearestAvailableToilet(for progress: AVEProgress?) -> AVEToilet? {
        toilets
            .filter { $0.status(for: progress) == .available }
            .min { abs($0.position - ticketPosition) < abs($1.position - ticketPosition) }
    }
}
