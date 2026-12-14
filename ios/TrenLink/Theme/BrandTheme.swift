import SwiftUI
import UIKit
import TrenLinkCore

/// Palette and typography tokens matching `android/cercanias/` ("MZA Cercanías").
public enum CercaniasStyle {
    public static let red = Color(hex: "#DC1B1F")
    public static let ink = Color(hex: "#0D0D0D")
    public static let fog = Color(hex: "#F0F1F6")
    public static let gray = Color(hex: "#595E67")
    public static let green = Color(hex: "#007852")
    public static let greenTint = Color(hex: "#E3F7EF")
    public static let blue = Color(hex: "#1259AD")
    public static let blueTint = Color(hex: "#E6F1FF")
    public static let borderGray = Color(hex: "#93959B")
    public static let amber = Color(hex: "#BF6A00")
    public static let mapBackground = Color(hex: "#F2F1EF")

    public static func font(_ size: CGFloat, bold: Bool = false, medium: Bool = false) -> Font {
        let name: String
        if bold {
            name = "CercaniasSans-700-Bold"
        } else if medium {
            name = "CercaniasSans-500-Medium"
        } else {
            name = "CercaniasSans-400-Regular"
        }
        return .custom(name, size: size)
    }

    public static func uiFont(_ size: CGFloat, bold: Bool = false) -> UIFont {
        let name = bold ? "CercaniasSans-700-Bold" : "CercaniasSans-400-Regular"
        return UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: bold ? .bold : .regular)
    }
}

/// Palette and typography tokens matching `android/enruta/` ("MZA · En ruta").
public enum EnRutaStyle {
    public static let purple = Color(hex: "#5B064B")
    public static let paper = Color(hex: "#F6F6F8")
    public static let ink = Color(hex: "#0F0F0F")
    public static let lilac = Color(hex: "#F3E8F0")
    public static let muted = Color(hex: "#676C73")
    public static let line = Color(hex: "#D8DDE4")
    public static let stopGrey = Color(hex: "#7E899A")
    public static let seatTeal = Color(hex: "#006B70")
    public static let routeGreen = Color(hex: "#235E3B")
    public static let routeGreenBg = Color(hex: "#E9F4EC")
    public static let delayBg = Color(hex: "#FAEFD8")
    public static let delayText = Color(hex: "#974400")
    public static let onTimeBg = Color(hex: "#E7F3E9")
    public static let onTimeText = Color(hex: "#206138")
    public static let occupiedAmber = Color(hex: "#894700")
    public static let outOfServiceRed = Color(hex: "#9A2D35")
    public static let directionBannerBg = Color(hex: "#E0EEFD")
    public static let directionBannerText = Color(hex: "#1E5290")
    public static let selectorBorder = Color(hex: "#ABB1BE")
    public static let mapPaper = Color(hex: "#F4F0E7")

    public static func font(_ size: CGFloat, bold: Bool = false, medium: Bool = false) -> Font {
        let name: String
        if bold {
            name = "RenfeSans-700-Bold"
        } else if medium {
            name = "RenfeSans-500-Medium"
        } else {
            name = "RenfeSans-400-Regular"
        }
        return .custom(name, size: size)
    }
}

@MainActor
public enum BundleAssetCache {
    private static var images: [String: UIImage] = [:]

    public static func webpImage(named name: String) -> UIImage? {
        if let cached = images[name] {
            return cached
        }
        guard let url = Bundle.main.url(forResource: name, withExtension: "webp"),
              let img = UIImage(contentsOfFile: url.path) else {
            return nil
        }
        images[name] = img
        return img
    }

    public static func jsonData(named name: String) -> Data? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            return nil
        }
        return try? Data(contentsOf: url)
    }
}
