import Foundation
import ActivityKit

public struct TrenLinkActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var mode: String // "cercanias_platform", "cercanias_ride", "ave_enruta"
        public var lineCode: String
        public var lineHexColor: String
        public var usesDarkText: Bool
        public var serviceTitle: String
        public var title: String
        public var summary: String
        public var announcement: String
        public var compactText: String
        public var speedKmh: Int
        public var progress: Double
        public var isSignalLost: Bool
        public var isWarning: Bool
        public var isPositive: Bool

        public init(
            mode: String,
            lineCode: String,
            lineHexColor: String,
            usesDarkText: Bool,
            serviceTitle: String,
            title: String,
            summary: String,
            announcement: String,
            compactText: String,
            speedKmh: Int,
            progress: Double,
            isSignalLost: Bool = false,
            isWarning: Bool = false,
            isPositive: Bool = false
        ) {
            self.mode = mode
            self.lineCode = lineCode
            self.lineHexColor = lineHexColor
            self.usesDarkText = usesDarkText
            self.serviceTitle = serviceTitle
            self.title = title
            self.summary = summary
            self.announcement = announcement
            self.compactText = compactText
            self.speedKmh = speedKmh
            self.progress = progress
            self.isSignalLost = isSignalLost
            self.isWarning = isWarning
            self.isPositive = isPositive
        }
    }

    public var identifier: String

    public init(identifier: String = "trenlink-live-update") {
        self.identifier = identifier
    }
}
