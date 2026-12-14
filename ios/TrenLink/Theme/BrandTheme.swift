import SwiftUI

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

/// Palette and typography tokens matching `android/enruta/` ("MZA · En ruta").
public enum EnRutaStyle {
    public static let aveNavy = Color(hex: "#001F4C")
    public static let purple = Color(hex: "#5B064B")
    public static let paper = Color(hex: "#F6F6F8")
    public static let ink = Color(hex: "#0F0F0F")
    public static let lilac = Color(hex: "#F3E8F0")
    public static let muted = Color(hex: "#676C73")
    public static let line = Color(hex: "#D8DDE4")
    public static let stopGrey = Color(hex: "#7E899A")
    public static let liveGreen = Color(hex: "#08783F")
    public static let delayBg = Color(hex: "#FAEFD8")
    public static let delayText = Color(hex: "#974400")
    public static let onTimeBg = Color(hex: "#E7F3E9")
    public static let onTimeText = Color(hex: "#206138")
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
    public static func jsonData(named name: String) -> Data? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            return nil
        }
        return try? Data(contentsOf: url)
    }
}
