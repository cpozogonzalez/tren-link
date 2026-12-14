import Foundation

public enum ServiceMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case cercanias
    case largaDistancia

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .cercanias: return "Cercanías"
        case .largaDistancia: return "AVE · Long Dist."
        }
    }
}

public enum AppLanguage: String, Codable, Sendable, CaseIterable, Identifiable {
    case es
    case en
    case fr
    case ca
    case eu
    case gl
    case de
    case ar
    case zh
    case uk

    public var id: String { rawValue }

    public static let picoLanguages: [AppLanguage] = [.es, .en, .fr, .ca, .eu, .gl]

    public var shortCode: String { rawValue.uppercased() }

    public var displayName: String {
        switch self {
        case .es: return "Español"
        case .en: return "English"
        case .fr: return "Français"
        case .ca: return "Català"
        case .eu: return "Euskara"
        case .gl: return "Galego"
        case .de: return "Deutsch"
        case .ar: return "العربية"
        case .zh: return "中文"
        case .uk: return "Українська"
        }
    }

    public var paTitle: String {
        switch self {
        case .es: return "Megafonía"
        case .en: return "Announcements"
        case .fr: return "Annonces"
        case .ca: return "Megafonia"
        case .eu: return "Megafonia"
        case .gl: return "Megafonía"
        case .de: return "Durchsagen"
        case .ar: return "الإعلانات"
        case .zh: return "列车广播"
        case .uk: return "Оголошення"
        }
    }

    public var flag: String {
        switch self {
        case .es: return "🇪🇸"
        case .en: return "🇬🇧"
        case .fr: return "🇫🇷"
        case .ca: return "🇪🇸"
        case .eu: return "🇪🇸"
        case .gl: return "🇪🇸"
        case .de: return "🇩🇪"
        case .ar: return "🇲🇦"
        case .zh: return "🇨🇳"
        case .uk: return "🇺🇦"
        }
    }

    public var bcp47Code: String {
        switch self {
        case .es: return "es-ES"
        case .en: return "en-GB"
        case .fr: return "fr-FR"
        case .ca: return "ca-ES"
        case .eu: return "eu-ES"
        case .gl: return "gl-ES"
        case .de: return "de-DE"
        case .ar: return "ar-SA"
        case .zh: return "zh-CN"
        case .uk: return "uk-UA"
        }
    }
}

public struct RenfeLine: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public let code: String
    public let name: String
    public let hexColor: String
    public let usesDarkText: Bool
    public let serviceMode: ServiceMode

    public init(
        id: String,
        code: String,
        name: String,
        hexColor: String,
        usesDarkText: Bool = false,
        serviceMode: ServiceMode = .cercanias
    ) {
        self.id = id
        self.code = code
        self.name = name
        self.hexColor = hexColor
        self.usesDarkText = usesDarkText
        self.serviceMode = serviceMode
    }
}

public struct Station: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public let name: String
    public let shortName: String
    public let latitude: Double
    public let longitude: Double
    public let lineCodes: [String]
    public let hasBLEBeacons: Bool
    public let isUnderground: Bool
    public let platforms: [Int]

    public init(
        id: String,
        name: String,
        shortName: String,
        latitude: Double,
        longitude: Double,
        lineCodes: [String],
        hasBLEBeacons: Bool,
        isUnderground: Bool,
        platforms: [Int]
    ) {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.latitude = latitude
        self.longitude = longitude
        self.lineCodes = lineCodes
        self.hasBLEBeacons = hasBLEBeacons
        self.isUnderground = isUnderground
        self.platforms = platforms
    }
}

public enum DepartureStatus: String, Codable, Sendable, Equatable {
    case onTime
    case delayed
    case incoming
    case atPlatform

    public var displayLabel: String {
        switch self {
        case .onTime: return "On time"
        case .delayed: return "Delayed"
        case .incoming: return "Arriving"
        case .atPlatform: return "At platform"
        }
    }
}

public enum DataSourceKind: String, Codable, Sendable, Equatable {
    case gtfsRT
    case ble
    case schedule

    public var badgeLabel: String {
        switch self {
        case .gtfsRT: return "Open Data"
        case .ble: return "BLE Direct"
        case .schedule: return "Scheduled"
        }
    }
}

public struct Departure: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let tripId: String
    public let trainNumber: String
    public let lineCode: String
    public let destination: String
    public let scheduledPlatform: Int
    public var currentPlatform: Int
    public var platformChanged: Bool
    public var minutesToArrival: Int
    public var delayMinutes: Int
    public var status: DepartureStatus
    public var wheelchairAccessible: Bool
    public var isBLEVerified: Bool
    public var source: DataSourceKind

    public init(
        id: String,
        tripId: String,
        trainNumber: String,
        lineCode: String,
        destination: String,
        scheduledPlatform: Int,
        currentPlatform: Int,
        platformChanged: Bool = false,
        minutesToArrival: Int,
        delayMinutes: Int = 0,
        status: DepartureStatus = .onTime,
        wheelchairAccessible: Bool = true,
        isBLEVerified: Bool = false,
        source: DataSourceKind = .schedule
    ) {
        self.id = id
        self.tripId = tripId
        self.trainNumber = trainNumber
        self.lineCode = lineCode
        self.destination = destination
        self.scheduledPlatform = scheduledPlatform
        self.currentPlatform = currentPlatform
        self.platformChanged = platformChanged
        self.minutesToArrival = minutesToArrival
        self.delayMinutes = delayMinutes
        self.status = status
        self.wheelchairAccessible = wheelchairAccessible
        self.isBLEVerified = isBLEVerified
        self.source = source
    }
}

public struct PlatformBeaconPayload: Codable, Sendable, Equatable {
    public let beaconId: String
    public let stationId: String
    public let stationName: String
    public let platform: Int
    public let incomingTrainNumber: String
    public let incomingLineCode: String
    public let incomingDestination: String
    public let arrivalSeconds: Int
    public let isTrainAtPlatform: Bool
    public let reassignedFromPlatform: Int?
    public let reassignedReason: String?
    public let expectedTrainRedirectPlatform: Int?
    public let expectedTrainLineCode: String?
    public let timestamp: TimeInterval

    public init(
        beaconId: String,
        stationId: String,
        stationName: String,
        platform: Int,
        incomingTrainNumber: String,
        incomingLineCode: String,
        incomingDestination: String,
        arrivalSeconds: Int,
        isTrainAtPlatform: Bool,
        reassignedFromPlatform: Int? = nil,
        reassignedReason: String? = nil,
        expectedTrainRedirectPlatform: Int? = nil,
        expectedTrainLineCode: String? = nil,
        timestamp: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.beaconId = beaconId
        self.stationId = stationId
        self.stationName = stationName
        self.platform = platform
        self.incomingTrainNumber = incomingTrainNumber
        self.incomingLineCode = incomingLineCode
        self.incomingDestination = incomingDestination
        self.arrivalSeconds = arrivalSeconds
        self.isTrainAtPlatform = isTrainAtPlatform
        self.reassignedFromPlatform = reassignedFromPlatform
        self.reassignedReason = reassignedReason
        self.expectedTrainRedirectPlatform = expectedTrainRedirectPlatform
        self.expectedTrainLineCode = expectedTrainLineCode
        self.timestamp = timestamp
    }
}

public struct LTVInfo: Codable, Sendable, Equatable {
    public let isActive: Bool
    public let limitKmh: Int
    public let normalKmh: Int
    public let segmentName: String
    public let reason: String
    public let estimatedDelayMinutes: Int
    public let adifCode: String

    public init(
        isActive: Bool,
        limitKmh: Int,
        normalKmh: Int,
        segmentName: String,
        reason: String,
        estimatedDelayMinutes: Int,
        adifCode: String
    ) {
        self.isActive = isActive
        self.limitKmh = limitKmh
        self.normalKmh = normalKmh
        self.segmentName = segmentName
        self.reason = reason
        self.estimatedDelayMinutes = estimatedDelayMinutes
        self.adifCode = adifCode
    }
}

public enum OccupancyLevel: String, Codable, Sendable, Equatable {
    case low
    case medium
    case high

    public var label: String {
        switch self {
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }
}

public enum ToiletState: String, Codable, Sendable, Equatable {
    case available
    case occupied
    case outOfService
    case none

    public var label: String {
        switch self {
        case .available: return "Available"
        case .occupied: return "Occupied"
        case .outOfService: return "Out of service"
        case .none: return "No restroom"
        }
    }
}

public struct CarOccupancy: Identifiable, Codable, Sendable, Equatable {
    public var id: Int { carNumber }
    public let carNumber: Int
    public let occupancyPercent: Int
    public let level: OccupancyLevel
    public let hasPMR: Bool
    public let hasBikes: Bool
    public let isQuietCar: Bool
    public let toiletState: ToiletState

    public init(
        carNumber: Int,
        occupancyPercent: Int,
        level: OccupancyLevel,
        hasPMR: Bool = false,
        hasBikes: Bool = false,
        isQuietCar: Bool = false,
        toiletState: ToiletState = .none
    ) {
        self.carNumber = carNumber
        self.occupancyPercent = occupancyPercent
        self.level = level
        self.hasPMR = hasPMR
        self.hasBikes = hasBikes
        self.isQuietCar = isQuietCar
        self.toiletState = toiletState
    }
}

public struct OnboardServices: Codable, Sendable, Equatable {
    public let hvacTemperatureC: Double
    public let hvacStatus: String
    public let wifiStatus: String
    public let wifiConnected: Bool
    public let cafeStatus: String?
    public let cafeCarNumber: Int?
    public let accessibilityStatus: String
    public let doorsSide: String

    public init(
        hvacTemperatureC: Double,
        hvacStatus: String,
        wifiStatus: String,
        wifiConnected: Bool,
        cafeStatus: String? = nil,
        cafeCarNumber: Int? = nil,
        accessibilityStatus: String,
        doorsSide: String
    ) {
        self.hvacTemperatureC = hvacTemperatureC
        self.hvacStatus = hvacStatus
        self.wifiStatus = wifiStatus
        self.wifiConnected = wifiConnected
        self.cafeStatus = cafeStatus
        self.cafeCarNumber = cafeCarNumber
        self.accessibilityStatus = accessibilityStatus
        self.doorsSide = doorsSide
    }
}

public struct UpcomingStop: Identifiable, Codable, Sendable, Equatable {
    public var id: String { stationId + "_" + scheduledTime }
    public let stationId: String
    public let stationName: String
    public let etaMinutes: Int
    public let scheduledTime: String
    public let isPassed: Bool
    public let isCurrent: Bool
    public let isNext: Bool
    public let platform: Int?
    public let connections: [String]

    public init(
        stationId: String,
        stationName: String,
        etaMinutes: Int,
        scheduledTime: String,
        isPassed: Bool = false,
        isCurrent: Bool = false,
        isNext: Bool = false,
        platform: Int? = nil,
        connections: [String] = []
    ) {
        self.stationId = stationId
        self.stationName = stationName
        self.etaMinutes = etaMinutes
        self.scheduledTime = scheduledTime
        self.isPassed = isPassed
        self.isCurrent = isCurrent
        self.isNext = isNext
        self.platform = platform
        self.connections = connections
    }
}

public struct OnboardTelemetryPayload: Codable, Sendable, Equatable {
    public let beaconId: String
    public let serviceMode: ServiceMode
    public let trainSeries: String
    public let trainNumber: String
    public let lineCode: String
    public let origin: String
    public let destination: String
    public let detectedCarNumber: Int
    public var speedKmh: Int
    public let maxSpeedKmh: Int
    public var inTunnel: Bool
    public var ltv: LTVInfo
    public let nextStopName: String
    public let nextStopEtaMinutes: Int
    public let distanceToNextStopKm: Double
    public let delayMinutes: Int
    public let stops: [UpcomingStop]
    public let cars: [CarOccupancy]
    public let services: OnboardServices
    public var timestamp: TimeInterval

    public init(
        beaconId: String,
        serviceMode: ServiceMode,
        trainSeries: String,
        trainNumber: String,
        lineCode: String,
        origin: String,
        destination: String,
        detectedCarNumber: Int,
        speedKmh: Int,
        maxSpeedKmh: Int,
        inTunnel: Bool,
        ltv: LTVInfo,
        nextStopName: String,
        nextStopEtaMinutes: Int,
        distanceToNextStopKm: Double,
        delayMinutes: Int,
        stops: [UpcomingStop],
        cars: [CarOccupancy],
        services: OnboardServices,
        timestamp: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.beaconId = beaconId
        self.serviceMode = serviceMode
        self.trainSeries = trainSeries
        self.trainNumber = trainNumber
        self.lineCode = lineCode
        self.origin = origin
        self.destination = destination
        self.detectedCarNumber = detectedCarNumber
        self.speedKmh = speedKmh
        self.maxSpeedKmh = maxSpeedKmh
        self.inTunnel = inTunnel
        self.ltv = ltv
        self.nextStopName = nextStopName
        self.nextStopEtaMinutes = nextStopEtaMinutes
        self.distanceToNextStopKm = distanceToNextStopKm
        self.delayMinutes = delayMinutes
        self.stops = stops
        self.cars = cars
        self.services = services
        self.timestamp = timestamp
    }
}

public enum PAUrgency: String, Codable, Sendable, Equatable {
    case info
    case warning
    case critical

    public var label: String {
        switch self {
        case .info: return "Notice"
        case .warning: return "Advisory"
        case .critical: return "Urgent"
        }
    }
}

public struct PAAnnouncement: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let source: String
    public let stationOrTrainLabel: String
    public let urgency: PAUrgency
    public let textEs: String
    public let translations: [String: String]
    public let confidence: Double
    public let timestamp: TimeInterval

    public init(
        id: String,
        source: String,
        stationOrTrainLabel: String,
        urgency: PAUrgency,
        textEs: String,
        translations: [String: String],
        confidence: Double,
        timestamp: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.source = source
        self.stationOrTrainLabel = stationOrTrainLabel
        self.urgency = urgency
        self.textEs = textEs
        self.translations = translations
        self.confidence = confidence
        self.timestamp = timestamp
    }

    public func text(for language: AppLanguage) -> String {
        if language == .es {
            return textEs
        }
        return translations[language.rawValue] ?? textEs
    }
}

public struct StationAlert: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let stopIds: [String]
    public let title: String
    public let description: String
    public let severity: PAUrgency
    public let isRealGTFS: Bool

    public init(
        id: String,
        stopIds: [String],
        title: String,
        description: String,
        severity: PAUrgency,
        isRealGTFS: Bool
    ) {
        self.id = id
        self.stopIds = stopIds
        self.title = title
        self.description = description
        self.severity = severity
        self.isRealGTFS = isRealGTFS
    }
}

public struct LiveTrainMarker: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let tripId: String
    public let lineCode: String
    public let trainNumber: String
    public let latitude: Double
    public let longitude: Double
    public let stopId: String?
    public let platform: Int?
    public let statusText: String
    public let isRealGTFS: Bool

    public init(
        id: String,
        tripId: String,
        lineCode: String,
        trainNumber: String,
        latitude: Double,
        longitude: Double,
        stopId: String?,
        platform: Int?,
        statusText: String,
        isRealGTFS: Bool = true
    ) {
        self.id = id
        self.tripId = tripId
        self.lineCode = lineCode
        self.trainNumber = trainNumber
        self.latitude = latitude
        self.longitude = longitude
        self.stopId = stopId
        self.platform = platform
        self.statusText = statusText
        self.isRealGTFS = isRealGTFS
    }
}

public struct RemoteControlEvent: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public var timestamp: TimeInterval
    public var displayMode: String // "platform", "onboard", "pa"
    public var accentStyle: String // "purple", "green", "amber", "red"
    public var lineCode: String
    public var trainNumber: String
    public var destination: String
    public var serviceTitle: String
    public var headline: String
    public var subheadline: String
    public var nextStopName: String
    public var etaMinutes: Int
    public var speedKmh: Int
    public var progress: Double
    public var ltvActive: Bool
    public var ltvLimitKmh: Int
    public var ltvReason: String
    public var delayMinutes: Int
    public var doorsSide: String
    public var inTunnel: Bool
    public var compactRightText: String
    public var latestPASubtitle: String
    public var platformAlert: String
    public var sendNotification: Bool
    public var notificationPolicy: String? // "smart", "always", "never"
    public var notificationTitle: String?
    public var notificationBody: String?
    public var urgency: PAUrgency

    public init(
        id: String = UUID().uuidString,
        timestamp: TimeInterval = Date().timeIntervalSince1970,
        displayMode: String = "onboard",
        accentStyle: String = "purple",
        lineCode: String = "C-4a",
        trainNumber: String = "27252",
        destination: String = "Alcobendas-S.S. Reyes",
        serviceTitle: String = "Cercanías Madrid",
        headline: String = "Nuevos Ministerios",
        subheadline: String = "Next stop in 4 min · Doors Right",
        nextStopName: String = "Nuevos Ministerios",
        etaMinutes: Int = 4,
        speedKmh: Int = 42,
        progress: Double = 0.58,
        ltvActive: Bool = true,
        ltvLimitKmh: Int = 45,
        ltvReason: String = "Adif Temporary Speed Restriction (TSR) in Sol Tunnel.",
        delayMinutes: Int = 4,
        doorsSide: String = "Right",
        inTunnel: Bool = true,
        compactRightText: String = "4m · 42",
        latestPASubtitle: String = "",
        platformAlert: String = "",
        sendNotification: Bool = false,
        notificationPolicy: String? = "smart",
        notificationTitle: String? = nil,
        notificationBody: String? = nil,
        urgency: PAUrgency = .info
    ) {
        self.id = id
        self.timestamp = timestamp
        self.displayMode = displayMode
        self.accentStyle = accentStyle
        self.lineCode = lineCode
        self.trainNumber = trainNumber
        self.destination = destination
        self.serviceTitle = serviceTitle
        self.headline = headline
        self.subheadline = subheadline
        self.nextStopName = nextStopName
        self.etaMinutes = etaMinutes
        self.speedKmh = speedKmh
        self.progress = progress
        self.ltvActive = ltvActive
        self.ltvLimitKmh = ltvLimitKmh
        self.ltvReason = ltvReason
        self.delayMinutes = delayMinutes
        self.doorsSide = doorsSide
        self.inTunnel = inTunnel
        self.compactRightText = compactRightText
        self.latestPASubtitle = latestPASubtitle
        self.platformAlert = platformAlert
        self.sendNotification = sendNotification
        self.notificationPolicy = notificationPolicy
        self.notificationTitle = notificationTitle
        self.notificationBody = notificationBody
        self.urgency = urgency
    }
}

public enum DeviceAlwaysOnDetector {
    private static let proModels: Set<String> = [
        "iPhone15,2", // iPhone 14 Pro
        "iPhone15,3", // iPhone 14 Pro Max
        "iPhone16,1", // iPhone 15 Pro
        "iPhone16,2", // iPhone 15 Pro Max
        "iPhone17,1", // iPhone 16 Pro
        "iPhone17,2"  // iPhone 16 Pro Max
    ]

    public static func supportsAlwaysOnDisplay(machineIdentifier: String) -> Bool {
        if proModels.contains(machineIdentifier) {
            return true
        }
        guard machineIdentifier.hasPrefix("iPhone") else {
            return false
        }
        let suffix = machineIdentifier.dropFirst("iPhone".count)
        let parts = suffix.split(separator: ",")
        if let majorStr = parts.first, let major = Int(majorStr), major >= 18 {
            return true
        }
        return false
    }
}

public enum NotificationDecision {
    public static func shouldPostNotification(
        event: RemoteControlEvent,
        hasAlwaysOnDisplay: Bool,
        isLiveActivityActive: Bool
    ) -> Bool {
        let policy = (event.notificationPolicy ?? "smart").lowercased()
        if policy == "never" {
            return false
        }
        if policy == "always" {
            return true
        }
        guard event.sendNotification else {
            return false
        }
        if hasAlwaysOnDisplay && isLiveActivityActive {
            return false
        }
        return true
    }
}
