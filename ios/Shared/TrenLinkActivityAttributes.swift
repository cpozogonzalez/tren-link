import Foundation
import ActivityKit

public struct TrenLinkActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var title: String
        public var summary: String
        public var announcement: String
        public var compactText: String
        public var headerSubtitle: String
        public var delayLabel: String
        public var speedKmh: Int
        public var progress: Double
        public var isDelayed: Bool

        public init(
            title: String,
            summary: String,
            announcement: String,
            compactText: String,
            headerSubtitle: String = "AVE Madrid → Granada · Demo",
            delayLabel: String = "+8 min",
            speedKmh: Int,
            progress: Double,
            isDelayed: Bool = false
        ) {
            self.title = title
            self.summary = summary
            self.announcement = announcement
            self.compactText = compactText
            self.headerSubtitle = headerSubtitle
            self.delayLabel = delayLabel
            self.speedKmh = speedKmh
            self.progress = progress
            self.isDelayed = isDelayed
        }
    }

    public var identifier: String

    public init(identifier: String = "ave-madrid-granada") {
        self.identifier = identifier
    }
}
