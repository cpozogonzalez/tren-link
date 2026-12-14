import Foundation
import Observation
import TrenLinkCore

@Observable
@MainActor
public final class CercaniasJourneyStore {
    public let routes: [CercaniasRoute]
    public var screen: CercaniasScreen = .plan
    public var reverse: Bool = false
    public var route: CercaniasRoute
    public var history: [CercaniasNotice] = []
    public var signal: Bool = true
    public var pmr: Bool = false
    public var coach: Int = 3
    public var wave: Int = 0
    public var step: Int = 0
    public var tick: Int = 0
    public var playing: Bool = false
    public var departure: Date = Date().addingTimeInterval(180)
    public var eventId: String = ""

    private var timerTask: Task<Void, Never>?
    public var onSyncLiveActivity: (() -> Void)?

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "en_GB")
        return f
    }()

    public init(routes: [CercaniasRoute]? = nil) {
        let loaded: [CercaniasRoute]
        if let routes, !routes.isEmpty {
            loaded = routes
        } else if let data = BundleAssetCache.jsonData(named: "routes"),
                  let decoded = try? CercaniasRouteLoader.decode(from: data),
                  !decoded.isEmpty {
            loaded = decoded
        } else {
            loaded = [
                CercaniasRoute(
                    line: "C-4a",
                    color: "#222E97",
                    stops: ["Chamartín", "Nuevos Ministerios", "Sol", "Atocha"],
                    destination: "Parla",
                    minutes: [0, 4, 8, 12],
                    train: "27345"
                ),
                CercaniasRoute(
                    line: "C-10",
                    color: "#A4C639",
                    stops: ["Chamartín", "Nuevos Ministerios", "Recoletos", "Atocha"],
                    destination: "Villalba",
                    minutes: [0, 4, 8, 13],
                    train: "20829"
                )
            ]
        }
        self.routes = loaded
        self.route = loaded[0]
    }

    public var options: [CercaniasRoute] {
        let origin = reverse ? "Atocha" : "Chamartín"
        return routes.filter { $0.stops.first == origin }
    }

    public var other: CercaniasRoute {
        options.first(where: { $0.via != route.via && $0.line != "C-1" }) ?? options.first ?? route
    }

    public var arrived: Bool {
        tick >= route.end
    }

    public var section: Int {
        CercaniasEngine.section(route: route, tick: tick)
    }

    public var nextStop: String {
        CercaniasEngine.nextStop(route: route, tick: tick)
    }

    public var limit: Bool {
        CercaniasEngine.isLimit(tick: tick)
    }

    public var delay: Int {
        CercaniasEngine.delayMinutes(tick: tick)
    }

    public var speed: Int {
        CercaniasEngine.speed(route: route, tick: tick)
    }

    public var elapsed: Double {
        CercaniasEngine.elapsedMinutes(route: route, tick: tick)
    }

    public var remaining: Int {
        CercaniasEngine.remainingMinutes(route: route, tick: tick)
    }

    public var untilNext: Int {
        CercaniasEngine.untilNextMinutes(route: route, tick: tick)
    }

    public var eta: String {
        time(minutesOffset: (route.minutes.last ?? 0) + delay)
    }

    public func time(minutesOffset: Int) -> String {
        let target = departure.addingTimeInterval(TimeInterval(minutesOffset * 60))
        return Self.timeFormatter.string(from: target)
    }

    public var packet: CercaniasPacket? {
        let received = CercaniasEngine.receivePacket(
            screen: screen,
            step: step,
            signal: signal,
            wave: wave,
            tick: tick,
            route: route,
            other: other
        )
        return received?.train == route.train ? received : nil
    }

    public var receivedBeaconPacket: CercaniasPacket? {
        CercaniasEngine.receivePacket(
            screen: screen,
            step: step,
            signal: signal,
            wave: wave,
            tick: tick,
            route: route,
            other: other
        )
    }

    public var recommendation: String {
        guard let pkt = packet else { return "Sin datos de ocupación" }
        let n = pkt.best(pmr: pmr)
        return "Coche \(n) · \(pkt.occupancy[n - 1]) % ocupado"
    }

    public func direction(from: Int, to: Int) -> String {
        CercaniasEngine.directionText(from: from, to: to)
    }

    public func messageTexts() -> [String] {
        CercaniasEngine.messageTexts(screen: screen, step: step, tick: tick, route: route, other: other)
    }

    public func announcement(for language: AppLanguage) -> String {
        if let first = history.first {
            return first.text(for: language)
        }
        let idx = AppLanguage.picoLanguages.firstIndex(of: language) ?? 0
        let texts = messageTexts()
        return idx < texts.count ? texts[idx] : (texts.first ?? "")
    }

    public func choose(_ r: CercaniasRoute) {
        let idx = options.firstIndex(of: r) ?? 0
        departure = Date().addingTimeInterval(TimeInterval((3 + idx * 3) * 60))
        route = r
        tick = 0
        step = 0
        history.removeAll()
        eventId = ""
        signal = true
        coach = 3
        wave = 0
        stopPlaying()
        screen = .detail
    }

    public func goBack() {
        stopPlaying()
        if screen == .ride {
            screen = .detail
            tick = 0
            step = 0
            history.removeAll()
            eventId = ""
        } else {
            let prev = max(0, screen.rawValue - 1)
            screen = CercaniasScreen(rawValue: prev) ?? .plan
        }
        onSyncLiveActivity?()
    }

    public func finishToPlanner() {
        stopPlaying()
        screen = .plan
        tick = 0
        step = 0
        eventId = ""
        onSyncLiveActivity?()
    }

    public func advance(_ t: Int) {
        tick = min(max(0, t), route.end)
        if arrived {
            stopPlaying()
        }
        if screen == .ride {
            record()
        }
        onSyncLiveActivity?()
    }

    public func setPlaying(_ shouldPlay: Bool) {
        if shouldPlay && !arrived {
            playing = true
            startTimerLoop()
        } else {
            stopPlaying()
        }
        onSyncLiveActivity?()
    }

    private func startTimerLoop() {
        timerTask?.cancel()
        timerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { break }
                if self.playing && self.screen == .ride {
                    self.advance(self.tick + 1)
                }
            }
        }
    }

    private func stopPlaying() {
        playing = false
        timerTask?.cancel()
        timerTask = nil
    }

    public func receiveTranscript(_ notice: CercaniasNotice) {
        guard signal,
              notice.texts.count == AppLanguage.picoLanguages.count,
              !notice.texts.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }),
              history.first?.id != notice.id else {
            return
        }
        history.insert(notice, at: 0)
        if history.count > 60 {
            history.removeLast(history.count - 60)
        }
        onSyncLiveActivity?()
    }

    public func receiveLivePico(_ pico: PicoDecodedNotice) {
        guard signal else { return }
        let orderedTexts = AppLanguage.picoLanguages.map { pico.text(for: $0) }
        let offset = screen == .platform ? step : Int(elapsed) + delay
        let notice = CercaniasNotice(
            id: "pico-\(pico.id)",
            time: time(minutesOffset: offset),
            source: "TrenLink BLE",
            texts: orderedTexts
        )
        receiveTranscript(notice)
    }

    public func demoTranscript() {
        let offset = screen == .platform ? step : Int(elapsed) + delay
        let notice = CercaniasNotice(
            id: "manual-\(Date().timeIntervalSince1970)",
            time: time(minutesOffset: offset),
            source: "TrenLink",
            texts: CercaniasEngine.demoTranscriptTexts()
        )
        receiveTranscript(notice)
    }

    public func record() {
        guard signal, screen.rawValue >= CercaniasScreen.platform.rawValue else { return }
        let id = screen == .platform ? "v\(step)" : "t\(nextStop)\(limit)\(arrived)"
        guard eventId != id else { return }
        eventId = id
        let offset = screen == .platform ? step : Int(elapsed) + delay
        receiveTranscript(
            CercaniasNotice(
                id: id,
                time: time(minutesOffset: offset),
                source: "TrenLink",
                texts: messageTexts()
            )
        )
    }
}
