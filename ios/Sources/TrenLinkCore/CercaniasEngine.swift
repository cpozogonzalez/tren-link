import Foundation

/// Models and pure calculation helpers matching `android/cercanias/` (`Journey.kt` and `Beacon.kt`).
public struct CercaniasRoute: Identifiable, Codable, Hashable, Sendable {
    public let line: String
    public let color: String
    public let stops: [String]
    public let destination: String
    public let minutes: [Int]
    public let train: String

    public init(
        line: String,
        color: String,
        stops: [String],
        destination: String,
        minutes: [Int],
        train: String
    ) {
        self.line = line
        self.color = color
        self.stops = stops
        self.destination = destination
        self.minutes = minutes
        self.train = train
    }

    public var id: String {
        "\(line)-\(train)-\(stops.first ?? "")-\(stops.last ?? "")"
    }

    public var via: String {
        stops.contains("Sol") ? "Sol" : "Recoletos"
    }

    public var track: Int {
        via == "Sol" ? 2 : 5
    }

    public var end: Int {
        20 * max(1, stops.count - 1)
    }

    /// Relative luminance matching Compose `Color.luminance() > 0.39`.
    public var usesDarkText: Bool {
        let cleaned = color.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        func linear(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        return luminance > 0.39
    }
}

public enum CercaniasRouteLoader {
    public static func decode(from data: Data) throws -> [CercaniasRoute] {
        try JSONDecoder().decode([CercaniasRoute].self, from: data)
    }
}

public struct CercaniasPacket: Equatable, Sendable {
    public let train: String
    public let occupancy: [Int]
    public let accessible: Set<Int>

    public init(train: String, occupancy: [Int], accessible: Set<Int> = [2, 5]) {
        self.train = train
        self.occupancy = occupancy
        self.accessible = accessible
    }

    public func best(pmr: Bool) -> Int {
        let candidates = (1...occupancy.count).filter { !pmr || accessible.contains($0) }
        return candidates.min { occupancy[$0 - 1] < occupancy[$1 - 1] } ?? 1
    }
}

public struct CercaniasNotice: Identifiable, Equatable, Sendable {
    public let id: String
    public let time: String
    public let source: String
    /// Texts ordered cleanly alongside `AppLanguage.picoLanguages` (`[es, en, fr, ca, eu, gl]`).
    public let texts: [String]

    public init(id: String, time: String, source: String, texts: [String]) {
        self.id = id
        self.time = time
        self.source = source
        self.texts = texts
    }

    public func text(for language: AppLanguage) -> String {
        let idx = AppLanguage.picoLanguages.firstIndex(of: language) ?? 0
        if idx < texts.count {
            return texts[idx]
        }
        return texts.first ?? ""
    }
}

public enum CercaniasScreen: Int, CaseIterable, Sendable {
    case plan = 0
    case detail = 1
    case platform = 2
    case ride = 3
}

public enum CercaniasEngine {
    public static func isLimit(tick: Int) -> Bool {
        (23...34).contains(tick)
    }

    public static func delayMinutes(tick: Int) -> Int {
        tick >= 23 ? 5 : 3
    }

    public static func section(route: CercaniasRoute, tick: Int) -> Int {
        min(tick / 20, max(0, route.stops.count - 2))
    }

    public static func nextStop(route: CercaniasRoute, tick: Int) -> String {
        let idx = section(route: route, tick: tick) + 1
        guard idx < route.stops.count else { return route.stops.last ?? route.destination }
        return route.stops[idx]
    }

    public static func speed(route: CercaniasRoute, tick: Int) -> Int {
        if tick >= route.end { return 0 }
        if isLimit(tick: tick) { return 25 }
        return min(74, min(tick % 20, 20 - (tick % 20)) * 10)
    }

    public static func elapsedMinutes(route: CercaniasRoute, tick: Int) -> Double {
        let arrived = tick >= route.end
        let sec = section(route: route, tick: tick)
        guard sec + 1 < route.minutes.count else {
            return Double(route.minutes.last ?? 0)
        }
        let m0 = Double(route.minutes[sec])
        let m1 = Double(route.minutes[sec + 1])
        let frac = arrived ? 1.0 : Double(tick % 20) / 20.0
        return m0 + (m1 - m0) * frac
    }

    public static func remainingMinutes(route: CercaniasRoute, tick: Int) -> Int {
        let lastMin = Double(route.minutes.last ?? 0)
        let base = Int(ceil(lastMin - elapsedMinutes(route: route, tick: tick)))
        let extra = isLimit(tick: tick) ? Int(ceil(Double(35 - tick) / 6.0)) : 0
        return base + extra
    }

    public static func untilNextMinutes(route: CercaniasRoute, tick: Int) -> Int {
        let sec = section(route: route, tick: tick)
        let lastMin = route.minutes.last ?? 0
        let nextMin = sec + 1 < route.minutes.count ? route.minutes[sec + 1] : lastMin
        return remainingMinutes(route: route, tick: tick) - lastMin + nextMin
    }

    public static func directionText(from: Int, to: Int) -> String {
        let count = abs(to - from)
        if count == 0 {
            return "Estás en el coche recomendado"
        }
        let unit = count == 1 ? "coche" : "coches"
        let dir = to < from ? "cabeza" : "cola"
        return "\(count) \(unit) hacia la \(dir) del tren"
    }

    public static func receivePacket(
        screen: CercaniasScreen,
        step: Int,
        signal: Bool,
        wave: Int,
        tick: Int,
        route: CercaniasRoute,
        other: CercaniasRoute
    ) -> CercaniasPacket? {
        if !signal || (screen == .platform && step == 1) {
            return nil
        }
        if screen == .platform && step == 0 {
            return CercaniasPacket(train: other.train, occupancy: [15, 35, 42, 80, 54, 39])
        }
        let values: [Int]
        switch (wave + tick / 20) % 3 {
        case 0:
            values = [82, 63, 91, 48, 22, 36]
        case 1:
            values = [64, 27, 83, 44, 72, 41]
        default:
            values = [43, 52, 80, 18, 35, 60]
        }
        return CercaniasPacket(train: route.train, occupancy: values)
    }

    public static func demoTranscriptTexts() -> [String] {
        [
            "Por favor, mantengan libres las puertas y faciliten el acceso a personas con movilidad reducida.",
            "Please keep the doors clear and allow access for passengers with reduced mobility.",
            "Merci de dégager les portes et de faciliter l’accès aux personnes à mobilité réduite.",
            "Deixeu les portes lliures i faciliteu el pas a les persones amb mobilitat reduïda.",
            "Utzi ateak libre eta erraztu mugikortasun urriko pertsonen sarbidea.",
            "Deixen libres as portas e faciliten o acceso ás persoas con mobilidade reducida."
        ]
    }

    public static func messageTexts(
        screen: CercaniasScreen,
        step: Int,
        tick: Int,
        route: CercaniasRoute,
        other: CercaniasRoute
    ) -> [String] {
        let v = route.track + 1
        let arrived = tick >= route.end
        let limit = isLimit(tick: tick)
        let next = nextStop(route: route, tick: tick)
        let finalStop = route.stops.last ?? route.destination

        if screen == .platform && step == 0 {
            return [
                "Por retraso del \(route.line), entrará primero el \(other.line) con destino \(other.destination).",
                "The \(route.line) is delayed. The \(other.line) to \(other.destination) will arrive first.",
                "Le \(route.line) est retardé. Le \(other.line) pour \(other.destination) entrera en premier.",
                "El \(route.line) va amb retard. Entrarà primer el \(other.line) amb destinació a \(other.destination).",
                "\(route.line) trena atzeratuta dator. \(other.destination) helmuga duen \(other.line) trena iritsiko da lehenengo.",
                "O \(route.line) leva atraso. Entrará primeiro o \(other.line) con destino a \(other.destination)."
            ]
        }
        if screen == .platform && step == 1 {
            return [
                "Atención, cambio de vía. El tren \(route.train) con destino \(route.destination) saldrá de la vía \(v).",
                "Platform change. Train \(route.train) to \(route.destination) will leave from platform \(v).",
                "Changement de voie. Le train \(route.train) pour \(route.destination) partira voie \(v).",
                "Canvi de via. El tren \(route.train) amb destinació a \(route.destination) sortirà per la via \(v).",
                "Trenbide aldaketa. \(route.destination) helmuga duen \(route.train) trena \(v). bidetik aterako da.",
                "Cambio de vía. O tren \(route.train) con destino a \(route.destination) sairá pola vía \(v)."
            ]
        }
        if screen == .platform {
            return [
                "Vía \(v). Tren \(route.line) con destino \(route.destination). Dejen salir antes de entrar.",
                "Platform \(v). \(route.line) to \(route.destination). Please let passengers off first.",
                "Voie \(v). \(route.line) pour \(route.destination). Merci de laisser descendre les voyageurs.",
                "Via \(v). Tren \(route.line) amb destinació a \(route.destination). Deixeu sortir abans d’entrar.",
                "\(v). bidea. \(route.destination) helmuga duen \(route.line) trena. Utzi irteten sartu aurretik.",
                "Vía \(v). Tren \(route.line) con destino a \(route.destination). Deixen saír antes de entrar."
            ]
        }
        if arrived {
            return [
                "Llegamos a \(finalStop). Recuerden recoger sus pertenencias.",
                "Arriving at \(finalStop). Please take all your belongings.",
                "Arrivée à \(finalStop). N’oubliez pas vos affaires.",
                "Arribem a \(finalStop). Recolliu les vostres pertinences.",
                "Helmugara iristen ari gara. \(finalStop). Hartu zuen gauzak.",
                "Chegamos a \(finalStop). Recollan as súas pertenzas."
            ]
        }
        if limit {
            return [
                "Circulamos a 25 km/h por obras en la vía. Acumulamos cinco minutos de retraso.",
                "Track works restrict speed to 25 km/h. We are five minutes late.",
                "Vitesse limitée à 25 km/h pour travaux. Notre retard est de cinq minutes.",
                "Circulem a 25 km/h per obres a la via. Portem cinc minuts de retard.",
                "Lanak direla eta, 25 km/h-ko abiaduran goaz. Bost minutuko atzerapena dugu.",
                "Circulamos a 25 km/h por obras na vía. Levamos cinco minutos de atraso."
            ]
        }
        return [
            "Próxima parada, \(next). \(next == finalStop ? "Prepárense para bajar." : "Correspondencia con Metro.")",
            "Next stop, \(next). \(next == finalStop ? "Please prepare to leave." : "Change here for the metro.")",
            "Prochain arrêt, \(next). \(next == finalStop ? "Préparez-vous à descendre." : "Correspondance avec le métro.")",
            "Pròxima parada, \(next). \(next == finalStop ? "Prepareu-vos per baixar." : "Enllaç amb el metro.")",
            "Hurrengo geltokia, \(next). \(next == finalStop ? "Prestatu jaisteko." : "Metroarekiko lotura.")",
            "Próxima parada, \(next). \(next == finalStop ? "Prepárense para baixar." : "Ligazón co metro.")"
        ]
    }
}
