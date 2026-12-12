import Foundation
import TrenLinkCore

public struct RenfeOpenDataSnapshot: Sendable {
    public let vehicleMarkers: [LiveTrainMarker]
    public let delaysByTripId: [String: Int]
    public let stationAlerts: [StationAlert]
    public let fetchedAt: Date
}

public actor RenfeOpenDataService {
    private let session: URLSession

    public init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 6.0
        config.timeoutIntervalForResource = 8.0
        self.session = URLSession(configuration: config)
    }

    public func fetchMadridLiveSnapshot() async throws -> RenfeOpenDataSnapshot {
        async let vpData = fetch(urlString: "https://gtfsrt.renfe.com/vehicle_positions.json")
        async let tuData = fetch(urlString: "https://gtfsrt.renfe.com/trip_updates.json")
        async let alertsData = fetch(urlString: "https://gtfsrt.renfe.com/alerts.json")

        let (vpBytes, tuBytes, alertBytes) = try await (vpData, tuData, alertsData)
        let decoder = JSONDecoder()

        let vpFeed = try decoder.decode(GTFSVehiclePositionsFeed.self, from: vpBytes)
        let tuFeed = try decoder.decode(GTFSTripUpdatesFeed.self, from: tuBytes)
        let alertsFeed = try decoder.decode(GTFSAlertsFeed.self, from: alertBytes)

        var markers: [LiveTrainMarker] = []
        for entity in vpFeed.entity ?? [] {
            guard let vehicle = entity.vehicle,
                  let lat = vehicle.position?.latitude,
                  let lon = vehicle.position?.longitude,
                  RenfeLabelParser.isMadridCoordinate(latitude: lat, longitude: lon) else {
                continue
            }
            let rawLabel = vehicle.vehicle?.label ?? vehicle.trip?.tripId ?? "C-?"
            let parsed = RenfeLabelParser.parse(rawLabel)
            let number = parsed.trainNumber.isEmpty ? (vehicle.vehicle?.id ?? "") : parsed.trainNumber
            markers.append(LiveTrainMarker(
                id: entity.id ?? UUID().uuidString,
                tripId: vehicle.trip?.tripId ?? "",
                lineCode: parsed.lineCode,
                trainNumber: number,
                latitude: lat,
                longitude: lon,
                stopId: vehicle.stopId,
                platform: parsed.platform,
                statusText: RenfeLabelParser.statusText(for: vehicle.currentStatus),
                isRealGTFS: true
            ))
        }

        var delays: [String: Int] = [:]
        for entity in tuFeed.entity ?? [] {
            guard let tripId = entity.tripUpdate?.trip?.tripId else { continue }
            let seconds = entity.tripUpdate?.delay ?? entity.tripUpdate?.stopTimeUpdate?.first?.arrival?.delay ?? 0
            delays[tripId] = max(0, Int(round(Double(seconds) / 60.0)))
        }

        let knownStationIds = Set(MadridCatalog.stations.map(\.id))
        var alerts: [StationAlert] = []
        for entity in alertsFeed.entity ?? [] {
            guard let alert = entity.alert else { continue }
            let stopIds = (alert.informedEntity ?? []).compactMap(\.stopId)
            let relevantToMadrid = stopIds.contains(where: { knownStationIds.contains($0) })
            let text = alert.descriptionText?.translation?.first?.text ?? alert.headerText?.translation?.first?.text ?? ""
            guard !text.isEmpty, relevantToMadrid || alerts.count < 4 else { continue }

            let severity: PAUrgency = text.uppercased().contains("AVERIA") || text.uppercased().contains("SIN SERVICIO") ? .warning : .info
            alerts.append(StationAlert(
                id: entity.id ?? UUID().uuidString,
                stopIds: stopIds,
                title: stopIds.first.flatMap { MadridCatalog.station(id: $0)?.shortName } ?? "Commuter Network Alert",
                description: text,
                severity: severity,
                isRealGTFS: true
            ))
            if alerts.count >= 12 { break }
        }

        return RenfeOpenDataSnapshot(
            vehicleMarkers: markers,
            delaysByTripId: delays,
            stationAlerts: alerts,
            fetchedAt: Date()
        )
    }

    private func fetch(urlString: String) async throws -> Data {
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
