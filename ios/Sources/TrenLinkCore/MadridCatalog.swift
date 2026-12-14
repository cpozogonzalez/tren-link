import Foundation

public struct MapCorridorSegment: Identifiable, Sendable, Equatable {
    public let id: String
    public let lineCode: String
    public let hexColor: String
    public let isUnderground: Bool
    public let stationIds: [String]

    public init(id: String, lineCode: String, hexColor: String, isUnderground: Bool, stationIds: [String]) {
        self.id = id
        self.lineCode = lineCode
        self.hexColor = hexColor
        self.isUnderground = isUnderground
        self.stationIds = stationIds
    }
}

public enum MadridCatalog {
    public static let lines: [RenfeLine] = [
        RenfeLine(id: "C-1", code: "C-1", name: "Príncipe Pío - Aeropuerto T4", hexColor: "#2D98BB"),
        RenfeLine(id: "C-2", code: "C-2", name: "Guadalajara - Chamartín", hexColor: "#266923"),
        RenfeLine(id: "C-3", code: "C-3", name: "Aranjuez - Chamartín", hexColor: "#D3187D"),
        RenfeLine(id: "C-4", code: "C-4", name: "Parla - Alcobendas / Colmenar", hexColor: "#1E0C7D"),
        RenfeLine(id: "C-4a", code: "C-4a", name: "Parla - Alcobendas-S.S. Reyes", hexColor: "#1E0C7D"),
        RenfeLine(id: "C-4b", code: "C-4b", name: "Parla - Colmenar Viejo", hexColor: "#1E0C7D"),
        RenfeLine(id: "C-5", code: "C-5", name: "Móstoles-El Soto - Humanes", hexColor: "#FDD017", usesDarkText: true),
        RenfeLine(id: "C-7", code: "C-7", name: "Alcalá de Henares - Príncipe Pío", hexColor: "#FB0F0C"),
        RenfeLine(id: "C-8", code: "C-8", name: "Guadalajara - Villalba / Cercedilla", hexColor: "#808080"),
        RenfeLine(id: "C-8a", code: "C-8a", name: "Guadalajara - El Escorial", hexColor: "#808080"),
        RenfeLine(id: "C-9", code: "C-9", name: "Cercedilla - Cotos", hexColor: "#F46515"),
        RenfeLine(id: "C-10", code: "C-10", name: "Villalba - Aeropuerto T4", hexColor: "#BAC12D", usesDarkText: true),
        RenfeLine(id: "AVE", code: "AVE", name: "High-Speed · S-103 Series", hexColor: "#72096A", serviceMode: .largaDistancia),
        RenfeLine(id: "ALVIA", code: "ALVIA", name: "Long Distance · Alvia", hexColor: "#72096A", serviceMode: .largaDistancia)
    ]

    public static func line(for code: String) -> RenfeLine {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines)
        if let found = lines.first(where: { $0.code.caseInsensitiveCompare(normalized) == .orderedSame }) {
            return found
        }
        let cleaned = normalized.replacingOccurrences(of: "-", with: "")
        if let found = lines.first(where: { $0.code.replacingOccurrences(of: "-", with: "").caseInsensitiveCompare(cleaned) == .orderedSame }) {
            return found
        }
        if normalized.uppercased().hasPrefix("AVE") || normalized.uppercased().hasPrefix("S-103") {
            return lines.first(where: { $0.code == "AVE" })!
        }
        return RenfeLine(id: normalized, code: normalized, name: "Line \(normalized)", hexColor: "#72096A")
    }

    public static let stations: [Station] = [
        Station(
            id: "18000",
            name: "Madrid-Atocha Cercanías",
            shortName: "Atocha",
            latitude: 40.40667,
            longitude: -3.68940,
            lineCodes: ["C-1", "C-2", "C-3", "C-4a", "C-4b", "C-5", "C-7", "C-8", "C-10"],
            hasBLEBeacons: true,
            isUnderground: false,
            platforms: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
        ),
        Station(
            id: "18101",
            name: "Sol",
            shortName: "Sol",
            latitude: 40.41695,
            longitude: -3.70353,
            lineCodes: ["C-3", "C-4a", "C-4b"],
            hasBLEBeacons: true,
            isUnderground: true,
            platforms: [1, 2]
        ),
        Station(
            id: "18002",
            name: "Nuevos Ministerios",
            shortName: "Nuevos Min.",
            latitude: 40.44638,
            longitude: -3.69214,
            lineCodes: ["C-1", "C-2", "C-3", "C-4a", "C-4b", "C-7", "C-8", "C-10"],
            hasBLEBeacons: true,
            isUnderground: true,
            platforms: [1, 2, 3, 4, 5, 6]
        ),
        Station(
            id: "17000",
            name: "Madrid-Chamartín-Clara Campoamor",
            shortName: "Chamartín",
            latitude: 40.47085,
            longitude: -3.68250,
            lineCodes: ["C-1", "C-2", "C-3", "C-4a", "C-4b", "C-7", "C-8", "C-10"],
            hasBLEBeacons: true,
            isUnderground: false,
            platforms: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
        ),
        Station(
            id: "18001",
            name: "Recoletos",
            shortName: "Recoletos",
            latitude: 40.42073,
            longitude: -3.69083,
            lineCodes: ["C-1", "C-2", "C-7", "C-8", "C-10"],
            hasBLEBeacons: true,
            isUnderground: true,
            platforms: [1, 2]
        ),
        Station(
            id: "18003",
            name: "Méndez Álvaro",
            shortName: "Méndez Álvaro",
            latitude: 40.39562,
            longitude: -3.67780,
            lineCodes: ["C-1", "C-5", "C-7", "C-10"],
            hasBLEBeacons: true,
            isUnderground: false,
            platforms: [1, 2, 3, 4]
        ),
        Station(
            id: "10000",
            name: "Príncipe Pío",
            shortName: "Príncipe Pío",
            latitude: 40.42117,
            longitude: -3.72047,
            lineCodes: ["C-1", "C-7", "C-10"],
            hasBLEBeacons: true,
            isUnderground: false,
            platforms: [1, 2, 3, 4, 5]
        ),
        Station(
            id: "10001",
            name: "Aravaca",
            shortName: "Aravaca",
            latitude: 40.44800,
            longitude: -3.78450,
            lineCodes: ["C-7", "C-10"],
            hasBLEBeacons: false,
            isUnderground: false,
            platforms: [1, 2]
        ),
        Station(
            id: "18004",
            name: "Delicias",
            shortName: "Delicias",
            latitude: 40.39880,
            longitude: -3.69410,
            lineCodes: ["C-1", "C-7", "C-10"],
            hasBLEBeacons: false,
            isUnderground: false,
            platforms: [1, 2]
        ),
        Station(
            id: "18005",
            name: "Pirámides",
            shortName: "Pirámides",
            latitude: 40.40270,
            longitude: -3.71150,
            lineCodes: ["C-1", "C-7", "C-10"],
            hasBLEBeacons: false,
            isUnderground: true,
            platforms: [1, 2]
        ),
        Station(
            id: "35600",
            name: "Embajadores",
            shortName: "Embajadores",
            latitude: 40.40540,
            longitude: -3.70240,
            lineCodes: ["C-5"],
            hasBLEBeacons: true,
            isUnderground: true,
            platforms: [1, 2]
        ),
        Station(
            id: "35601",
            name: "Laguna",
            shortName: "Laguna",
            latitude: 40.39910,
            longitude: -3.74480,
            lineCodes: ["C-5"],
            hasBLEBeacons: false,
            isUnderground: true,
            platforms: [1, 2]
        ),
        Station(
            id: "35602",
            name: "Aluche",
            shortName: "Aluche",
            latitude: 40.38530,
            longitude: -3.76060,
            lineCodes: ["C-5"],
            hasBLEBeacons: false,
            isUnderground: false,
            platforms: [1, 2]
        ),
        Station(
            id: "98304",
            name: "Fuente de la Mora",
            shortName: "Fuente Mora",
            latitude: 40.48470,
            longitude: -3.66320,
            lineCodes: ["C-1", "C-10"],
            hasBLEBeacons: true,
            isUnderground: false,
            platforms: [1, 2]
        ),
        Station(
            id: "98305",
            name: "Valdebebas",
            shortName: "Valdebebas",
            latitude: 40.48200,
            longitude: -3.61640,
            lineCodes: ["C-1", "C-10"],
            hasBLEBeacons: true,
            isUnderground: false,
            platforms: [1, 2]
        ),
        Station(
            id: "98003",
            name: "Aeropuerto T4",
            shortName: "Aeropuerto T4",
            latitude: 40.49180,
            longitude: -3.59330,
            lineCodes: ["C-1", "C-10"],
            hasBLEBeacons: true,
            isUnderground: true,
            platforms: [1, 2]
        ),
        Station(
            id: "19003",
            name: "Alcobendas-S.S. Reyes",
            shortName: "Alcobendas",
            latitude: 40.54642,
            longitude: -3.63512,
            lineCodes: ["C-4a"],
            hasBLEBeacons: true,
            isUnderground: true,
            platforms: [1, 2]
        ),
        Station(
            id: "37012",
            name: "Parla",
            shortName: "Parla",
            latitude: 40.23710,
            longitude: -3.76970,
            lineCodes: ["C-4a", "C-4b"],
            hasBLEBeacons: true,
            isUnderground: false,
            platforms: [1, 2, 3]
        ),
        Station(
            id: "60200",
            name: "Aranjuez",
            shortName: "Aranjuez",
            latitude: 40.03290,
            longitude: -3.61810,
            lineCodes: ["C-3"],
            hasBLEBeacons: false,
            isUnderground: false,
            platforms: [1, 2, 3]
        ),
        Station(
            id: "70105",
            name: "Alcalá de Henares",
            shortName: "Alcalá Henares",
            latitude: 40.48920,
            longitude: -3.36800,
            lineCodes: ["C-2", "C-7", "C-8"],
            hasBLEBeacons: false,
            isUnderground: false,
            platforms: [1, 2, 3, 4]
        )
    ]

    public static func station(id: String) -> Station? {
        stations.first(where: { $0.id == id })
    }

    public static let corridorSegments: [MapCorridorSegment] = [
        MapCorridorSegment(
            id: "tunel-sol-c4",
            lineCode: "C-4a",
            hexColor: "#1E0C7D",
            isUnderground: true,
            stationIds: ["18000", "18101", "18002", "17000"]
        ),
        MapCorridorSegment(
            id: "ramal-alcobendas-c4a",
            lineCode: "C-4a",
            hexColor: "#1E0C7D",
            isUnderground: false,
            stationIds: ["17000", "19003"]
        ),
        MapCorridorSegment(
            id: "ramal-parla-c4",
            lineCode: "C-4a",
            hexColor: "#1E0C7D",
            isUnderground: false,
            stationIds: ["37012", "18000"]
        ),
        MapCorridorSegment(
            id: "tunel-recoletos-c2",
            lineCode: "C-2",
            hexColor: "#266923",
            isUnderground: true,
            stationIds: ["18000", "18001", "18002", "17000"]
        ),
        MapCorridorSegment(
            id: "corredor-henares-c2",
            lineCode: "C-2",
            hexColor: "#266923",
            isUnderground: false,
            stationIds: ["18000", "70105"]
        ),
        MapCorridorSegment(
            id: "ramal-aeropuerto-c1",
            lineCode: "C-1",
            hexColor: "#2D98BB",
            isUnderground: false,
            stationIds: ["10000", "18005", "18004", "18003", "18000", "18001", "18002", "17000", "98304", "98305", "98003"]
        ),
        MapCorridorSegment(
            id: "corredor-c5",
            lineCode: "C-5",
            hexColor: "#FDD017",
            isUnderground: true,
            stationIds: ["35602", "35601", "35600", "18000", "18003"]
        ),
        MapCorridorSegment(
            id: "corredor-c3-sur",
            lineCode: "C-3",
            hexColor: "#D3187D",
            isUnderground: false,
            stationIds: ["60200", "18000"]
        )
    ]

    public static func defaultDepartures(for stationId: String, mode: ServiceMode) -> [Departure] {
        if mode == .largaDistancia {
            return [
                Departure(
                    id: "AVE-03102",
                    tripId: "AVE-03102",
                    trainNumber: "03102",
                    lineCode: "AVE",
                    destination: "Barcelona Sants",
                    scheduledPlatform: 2,
                    currentPlatform: 2,
                    minutesToArrival: 6,
                    delayMinutes: 0,
                    status: .incoming,
                    isBLEVerified: true,
                    source: .ble
                ),
                Departure(
                    id: "AVE-02114",
                    tripId: "AVE-02114",
                    trainNumber: "02114",
                    lineCode: "AVE",
                    destination: "Sevilla Santa Justa",
                    scheduledPlatform: 7,
                    currentPlatform: 7,
                    minutesToArrival: 18,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                ),
                Departure(
                    id: "ALVIA-04120",
                    tripId: "ALVIA-04120",
                    trainNumber: "04120",
                    lineCode: "ALVIA",
                    destination: "Pamplona · Iruña",
                    scheduledPlatform: 5,
                    currentPlatform: 6,
                    platformChanged: true,
                    minutesToArrival: 24,
                    delayMinutes: 5,
                    status: .delayed,
                    source: .schedule
                )
            ]
        }

        switch stationId {
        case "18000": // Atocha Cercanías
            return [
                Departure(
                    id: "1045S27252C4a",
                    tripId: "1045S27252C4a",
                    trainNumber: "27252",
                    lineCode: "C-4a",
                    destination: "Alcobendas-S.S. Reyes",
                    scheduledPlatform: 4,
                    currentPlatform: 4,
                    minutesToArrival: 2,
                    delayMinutes: 0,
                    status: .incoming,
                    isBLEVerified: true,
                    source: .ble
                ),
                Departure(
                    id: "1045S23104C3",
                    tripId: "1045S23104C3",
                    trainNumber: "23104",
                    lineCode: "C-3",
                    destination: "Aranjuez",
                    scheduledPlatform: 3,
                    currentPlatform: 4,
                    platformChanged: true,
                    minutesToArrival: 1,
                    delayMinutes: 7,
                    status: .delayed,
                    source: .schedule
                ),
                Departure(
                    id: "1045S19850C1",
                    tripId: "1045S19850C1",
                    trainNumber: "19850",
                    lineCode: "C-1",
                    destination: "Aeropuerto T4",
                    scheduledPlatform: 2,
                    currentPlatform: 2,
                    minutesToArrival: 5,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                ),
                Departure(
                    id: "1045S27936C5",
                    tripId: "1045S27936C5",
                    trainNumber: "27936",
                    lineCode: "C-5",
                    destination: "Móstoles-El Soto",
                    scheduledPlatform: 9,
                    currentPlatform: 9,
                    minutesToArrival: 7,
                    delayMinutes: 2,
                    status: .delayed,
                    source: .schedule
                ),
                Departure(
                    id: "1045S75512C2",
                    tripId: "1045S75512C2",
                    trainNumber: "75512",
                    lineCode: "C-2",
                    destination: "Guadalajara",
                    scheduledPlatform: 1,
                    currentPlatform: 1,
                    minutesToArrival: 11,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                ),
                Departure(
                    id: "1045S75228C10",
                    tripId: "1045S75228C10",
                    trainNumber: "75228",
                    lineCode: "C-10",
                    destination: "Villalba",
                    scheduledPlatform: 8,
                    currentPlatform: 8,
                    minutesToArrival: 14,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                )
            ]
        case "17000": // Chamartín
            return [
                Departure(
                    id: "1045S27260C4a",
                    tripId: "1045S27260C4a",
                    trainNumber: "27260",
                    lineCode: "C-4a",
                    destination: "Parla (via Sol)",
                    scheduledPlatform: 6,
                    currentPlatform: 6,
                    minutesToArrival: 3,
                    delayMinutes: 0,
                    status: .incoming,
                    isBLEVerified: true,
                    source: .ble
                ),
                Departure(
                    id: "1045S19860C1",
                    tripId: "1045S19860C1",
                    trainNumber: "19860",
                    lineCode: "C-1",
                    destination: "Aeropuerto T4",
                    scheduledPlatform: 4,
                    currentPlatform: 5,
                    platformChanged: true,
                    minutesToArrival: 6,
                    delayMinutes: 4,
                    status: .delayed,
                    source: .schedule
                ),
                Departure(
                    id: "1045S75240C10",
                    tripId: "1045S75240C10",
                    trainNumber: "75240",
                    lineCode: "C-10",
                    destination: "Príncipe Pío",
                    scheduledPlatform: 8,
                    currentPlatform: 8,
                    minutesToArrival: 9,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                ),
                Departure(
                    id: "1045S59030C8a",
                    tripId: "1045S59030C8a",
                    trainNumber: "59030",
                    lineCode: "C-8a",
                    destination: "El Escorial",
                    scheduledPlatform: 3,
                    currentPlatform: 3,
                    minutesToArrival: 15,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                )
            ]
        case "18101": // Sol
            return [
                Departure(
                    id: "1045S27252C4a-SOL",
                    tripId: "1045S27252C4a",
                    trainNumber: "27252",
                    lineCode: "C-4a",
                    destination: "Alcobendas-S.S. Reyes",
                    scheduledPlatform: 1,
                    currentPlatform: 1,
                    minutesToArrival: 4,
                    delayMinutes: 4,
                    status: .delayed,
                    isBLEVerified: true,
                    source: .ble
                ),
                Departure(
                    id: "1045S23110C3-SOL",
                    tripId: "1045S23110C3",
                    trainNumber: "23110",
                    lineCode: "C-3",
                    destination: "Chamartín",
                    scheduledPlatform: 1,
                    currentPlatform: 1,
                    minutesToArrival: 9,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                ),
                Departure(
                    id: "1045S27265C4b-SOL",
                    tripId: "1045S27265C4b",
                    trainNumber: "27265",
                    lineCode: "C-4b",
                    destination: "Parla",
                    scheduledPlatform: 2,
                    currentPlatform: 2,
                    minutesToArrival: 5,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                )
            ]
        default:
            let station = station(id: stationId)
            let lineCode = station?.lineCodes.first ?? "C-4a"
            return [
                Departure(
                    id: "LOC-\(stationId)-1",
                    tripId: "LOC-\(stationId)-1",
                    trainNumber: "27301",
                    lineCode: lineCode,
                    destination: stationId == "18002" ? "Chamartín" : "Madrid-Atocha Cercanías",
                    scheduledPlatform: 1,
                    currentPlatform: 1,
                    minutesToArrival: 4,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                ),
                Departure(
                    id: "LOC-\(stationId)-2",
                    tripId: "LOC-\(stationId)-2",
                    trainNumber: "27304",
                    lineCode: station?.lineCodes.last ?? "C-10",
                    destination: stationId == "10000" ? "Aeropuerto T4" : "Sol · Parla",
                    scheduledPlatform: 2,
                    currentPlatform: 2,
                    minutesToArrival: 11,
                    delayMinutes: 0,
                    status: .onTime,
                    source: .schedule
                )
            ]
        }
    }
}
