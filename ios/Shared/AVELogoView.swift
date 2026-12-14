import SwiftUI

/// Official AVE vector mark translated cleanly from `android/enruta/src/main/res/drawable/logo_ave_m.xml`.
public struct AVELogoShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let minY: CGFloat = 5.5
        let vbWidth: CGFloat = 57.154
        let vbHeight: CGFloat = 15.2

        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(
                x: rect.minX + (x / vbWidth) * rect.width,
                y: rect.minY + ((y - minY) / vbHeight) * rect.height
            )
        }

        var path = Path()

        // Path 1: E
        path.move(to: p(43.07, 20.123))
        path.addLine(to: p(43.07, 5.869))
        path.addLine(to: p(56.982, 5.869))
        path.addLine(to: p(56.982, 8.376))
        path.addLine(to: p(46.097, 8.376))
        path.addLine(to: p(46.097, 11.632))
        path.addLine(to: p(54.913, 11.632))
        path.addLine(to: p(54.913, 14.12))
        path.addLine(to: p(46.097, 14.12))
        path.addLine(to: p(46.097, 17.615))
        path.addLine(to: p(57.154, 17.615))
        path.addLine(to: p(57.154, 20.122))
        path.addLine(to: p(43.07, 20.122))
        path.closeSubpath()

        // Path 2: A outer contour
        path.move(to: p(11.398, 5.869))
        path.addLine(to: p(8.955, 5.869))
        path.addLine(to: p(0, 20.123))
        path.addLine(to: p(3.443, 20.123))
        path.addLine(to: p(5.39, 17.023))
        path.addLine(to: p(14.962, 17.023))
        path.addLine(to: p(16.909, 20.123))
        path.addLine(to: p(20.353, 20.123))
        path.closeSubpath()

        // Path 2: A inner cutout (filled with even-odd rule)
        path.move(to: p(7.197, 14.147))
        path.addLine(to: p(10.175, 9.407))
        path.addLine(to: p(13.153, 14.147))
        path.closeSubpath()

        // Path 3: V left crescent
        path.move(to: p(22.469, 6.797))
        path.addCurve(
            to: p(23.843, 5.694),
            control1: p(22.898, 6.377),
            control2: p(23.355, 6.003)
        )
        path.addLine(to: p(23.843, 19.251))
        path.addCurve(
            to: p(22.469, 18.15),
            control1: p(23.355, 18.941),
            control2: p(22.898, 18.57)
        )
        path.addCurve(
            to: p(22.469, 6.797),
            control1: p(19.267, 15.015),
            control2: p(19.263, 9.931)
        )
        path.closeSubpath()

        // Path 4: V curved swoosh
        path.move(to: p(25.73, 20.206))
        path.addCurve(
            to: p(36.188, 16.306),
            control1: p(26.504, 20.356),
            control2: p(31.589, 20.906)
        )
        path.addCurve(
            to: p(40.108, 5.827),
            control1: p(40.822, 11.671),
            control2: p(40.258, 6.601)
        )
        path.addLine(to: p(25.729, 20.206))
        path.closeSubpath()

        return path
    }
}

public struct AVELogoView: View {
    public let color: Color
    public let height: CGFloat

    public init(color: Color = Color(red: 0, green: 31 / 255, blue: 76 / 255), height: CGFloat = 16) {
        self.color = color
        self.height = height
    }

    public var body: some View {
        AVELogoShape()
            .fill(color, style: FillStyle(eoFill: true))
            .aspectRatio(57.154 / 15.2, contentMode: .fit)
            .frame(height: height)
            .accessibilityLabel("AVE")
    }
}
