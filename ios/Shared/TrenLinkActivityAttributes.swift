import Foundation
import ActivityKit

public struct TrenLinkActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var nextStopName: String
        public var etaMinutes: Int
        public var speedKmh: Int
        public var ltvActive: Bool
        public var ltvLimitKmh: Int
        public var ltvReason: String
        public var delayMinutes: Int
        public var doorsSide: String
        public var viaBLE: Bool
        public var inTunnel: Bool
        public var latestPASubtitle: String
        public var platformAlert: String

        public init(
            nextStopName: String,
            etaMinutes: Int,
            speedKmh: Int,
            ltvActive: Bool,
            ltvLimitKmh: Int,
            ltvReason: String,
            delayMinutes: Int,
            doorsSide: String,
            viaBLE: Bool,
            inTunnel: Bool,
            latestPASubtitle: String,
            platformAlert: String
        ) {
            self.nextStopName = nextStopName
            self.etaMinutes = etaMinutes
            self.speedKmh = speedKmh
            self.ltvActive = ltvActive
            self.ltvLimitKmh = ltvLimitKmh
            self.ltvReason = ltvReason
            self.delayMinutes = delayMinutes
            self.doorsSide = doorsSide
            self.viaBLE = viaBLE
            self.inTunnel = inTunnel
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
