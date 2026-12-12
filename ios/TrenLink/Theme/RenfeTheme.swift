import SwiftUI
import TrenLinkCore

public enum RenfeTheme {
    /// Renfe corporate purple (#72096A)
    public static let renfePurple = Color(red: 114 / 255, green: 9 / 255, blue: 106 / 255)
    /// Dark header purple (#4C0547)
    public static let renfeDarkPurple = Color(red: 76 / 255, green: 5 / 255, blue: 71 / 255)
    /// Classic Cercanías red (#E30613)
    public static let cercaniasRed = Color(red: 227 / 255, green: 6 / 255, blue: 19 / 255)

    public static let confirmGreen = Color(red: 14 / 255, green: 138 / 255, blue: 75 / 255)
    public static let warningAmber = Color(red: 217 / 255, green: 119 / 255, blue: 6 / 255)
    public static let dangerRed = Color(red: 220 / 255, green: 38 / 255, blue: 38 / 255)

    public static let headerGradient = LinearGradient(
        colors: [renfeDarkPurple, renfePurple],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let groupedBackground = Color(.systemGroupedBackground)
    public static let cardBackground = Color(.secondarySystemGroupedBackground)
}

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

struct RenfeLineBadge: View {
    let lineCode: String
    var font: Font = .caption.bold()
    var horizontalPadding: CGFloat = 8
    var verticalPadding: CGFloat = 4

    private var line: RenfeLine {
        MadridCatalog.line(for: lineCode)
    }

    var body: some View {
        Text(line.code)
            .font(font)
            .foregroundStyle(line.usesDarkText ? Color.black : Color.white)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(Color(hex: line.hexColor), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

struct StatusPill: View {
    let title: String
    let systemImage: String
    let tint: Color

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption2.bold())
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(tint.opacity(0.16), in: Capsule())
            .foregroundStyle(tint)
    }
}
