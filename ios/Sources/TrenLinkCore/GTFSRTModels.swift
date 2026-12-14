import Foundation

public struct GTFSRTFeedHeader: Decodable, Sendable {
    public let gtfsRealtimeVersion: String?
    public let timestamp: String?
}

public struct GTFSVehiclePositionsFeed: Decodable, Sendable {
    public let header: GTFSRTFeedHeader?
    public let entity: [GTFSVehicleEntity]?
}

public struct GTFSVehicleEntity: Decodable, Sendable {
    public let id: String?
    public let vehicle: GTFSVehiclePosition?
}

public struct GTFSVehiclePosition: Decodable, Sendable {
    public let trip: GTFSTripDescriptor?
    public let position: GTFSPosition?
    public let currentStatus: String?
    public let timestamp: String?
    public let stopId: String?
    public let vehicle: GTFSVehicleDescriptor?
}

public struct GTFSTripDescriptor: Decodable, Sendable {
    public let tripId: String?
    public let scheduleRelationship: String?
}

public struct GTFSPosition: Decodable, Sendable {
    public let latitude: Double?
    public let longitude: Double?
}

public struct GTFSVehicleDescriptor: Decodable, Sendable {
    public let id: String?
    public let label: String?
    public let wheelchairAccessible: String?
}

public struct GTFSTripUpdatesFeed: Decodable, Sendable {
    public let header: GTFSRTFeedHeader?
    public let entity: [GTFSTripUpdateEntity]?
}

public struct GTFSTripUpdateEntity: Decodable, Sendable {
    public let id: String?
    public let tripUpdate: GTFSTripUpdate?
}

public struct GTFSTripUpdate: Decodable, Sendable {
    public let trip: GTFSTripDescriptor?
    public let stopTimeUpdate: [GTFSStopTimeUpdate]?
    public let vehicle: GTFSVehicleDescriptor?
    public let delay: Int?
}

public struct GTFSStopTimeUpdate: Decodable, Sendable {
    public let arrival: GTFSStopTimeEvent?
    public let departure: GTFSStopTimeEvent?
    public let stopId: String?
}

public struct GTFSStopTimeEvent: Decodable, Sendable {
    public let delay: Int?
    public let time: String?
}

public struct GTFSAlertsFeed: Decodable, Sendable {
    public let header: GTFSRTFeedHeader?
    public let entity: [GTFSAlertEntity]?
}

public struct GTFSAlertEntity: Decodable, Sendable {
    public let id: String?
    public let alert: GTFSAlert?
}

public struct GTFSAlert: Decodable, Sendable {
    public let informedEntity: [GTFSInformedEntity]?
    public let headerText: GTFSTranslatedString?
    public let descriptionText: GTFSTranslatedString?
}

public struct GTFSInformedEntity: Decodable, Sendable {
    public let stopId: String?
    public let routeId: String?
}

public struct GTFSTranslatedString: Decodable, Sendable {
    public let translation: [GTFSTranslation]?
}

public struct GTFSTranslation: Decodable, Sendable {
    public let text: String?
    public let language: String?
}

public struct ParsedRenfeLabel: Sendable, Equatable {
    public let lineCode: String
    public let trainNumber: String
    public let platform: Int?
}

public enum RenfeLabelParser {
    /// Parses labels like "C2-75512-PLATF.(3)", "C4a-27252-PLATF.(2)", "C5-27933"
    public static func parse(_ label: String) -> ParsedRenfeLabel {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.components(separatedBy: "-")

        var rawLine = parts.first ?? trimmed
        if rawLine.uppercased().hasPrefix("C") && !rawLine.contains("-") && rawLine.count >= 2 {
            let suffix = rawLine.dropFirst()
            rawLine = "C-\(suffix)"
        }

        let trainNumber = parts.count >= 2 ? parts[1] : ""

        var platform: Int?
        if let platPart = parts.first(where: { $0.uppercased().contains("PLATF") }) {
            let digits = platPart.filter { $0.isNumber }
            if let value = Int(digits) {
                platform = value
            }
        }

        return ParsedRenfeLabel(
            lineCode: rawLine,
            trainNumber: trainNumber,
            platform: platform
        )
    }

    public static func isMadridCoordinate(latitude: Double, longitude: Double) -> Bool {
        (40.0...40.85).contains(latitude) && (-4.35 ... -3.1).contains(longitude)
    }

    public static func statusText(for currentStatus: String?) -> String {
        switch currentStatus {
        case "STOPPED_AT": return "Stopped at station"
        case "INCOMING_AT": return "Arriving at station"
        case "IN_TRANSIT_TO": return "In transit"
        default: return "In service"
        }
    }
}
