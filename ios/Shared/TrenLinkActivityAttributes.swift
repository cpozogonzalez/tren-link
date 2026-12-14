import Foundation
import ActivityKit

public struct TrenLinkActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var displayMode: String
        public var accentStyle: String
        public var liveLineCode: String
        public var liveLineHexColor: String
        public var liveUsesDarkText: Bool
        public var liveTrainNumber: String
        public var liveDestination: String
        public var liveServiceTitle: String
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
        public var viaBLE: Bool
        public var inTunnel: Bool
        public var compactRightText: String
        public var latestPASubtitle: String
        public var platformAlert: String

        public init(
            displayMode: String = "onboard",
            accentStyle: String = "purple",
            liveLineCode: String = "C-4a",
            liveLineHexColor: String = "#1E0C7D",
            liveUsesDarkText: Bool = false,
            liveTrainNumber: String = "27252",
            liveDestination: String = "Alcobendas-S.S. Reyes",
            liveServiceTitle: String = "Cercanías Madrid",
            headline: String = "Nuevos Ministerios",
            subheadline: String = "In 4 min · Doors Right",
            nextStopName: String,
            etaMinutes: Int,
            speedKmh: Int,
            progress: Double = 0.5,
            ltvActive: Bool,
            ltvLimitKmh: Int,
            ltvReason: String,
            delayMinutes: Int,
            doorsSide: String,
            viaBLE: Bool,
            inTunnel: Bool,
            compactRightText: String = "",
            latestPASubtitle: String,
            platformAlert: String
        ) {
            self.displayMode = displayMode
            self.accentStyle = accentStyle
            self.liveLineCode = liveLineCode
            self.liveLineHexColor = liveLineHexColor
            self.liveUsesDarkText = liveUsesDarkText
            self.liveTrainNumber = liveTrainNumber
            self.liveDestination = liveDestination
            self.liveServiceTitle = liveServiceTitle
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
            self.viaBLE = viaBLE
            self.inTunnel = inTunnel
            self.compactRightText = compactRightText
            self.latestPASubtitle = latestPASubtitle
            self.platformAlert = platformAlert
        }
    }

    public var lineCode: String
    public var lineHexColor: String
    public var usesDarkText: Bool
    public var trainNumber: String
    public var destination: String
    public var serviceTitle: String

    public init(
        lineCode: String,
        lineHexColor: String,
        usesDarkText: Bool,
        trainNumber: String,
        destination: String,
        serviceTitle: String
    ) {
        self.lineCode = lineCode
        self.lineHexColor = lineHexColor
        self.usesDarkText = usesDarkText
        self.trainNumber = trainNumber
        self.destination = destination
        self.serviceTitle = serviceTitle
    }
}
