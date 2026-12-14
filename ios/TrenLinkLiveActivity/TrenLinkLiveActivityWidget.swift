import ActivityKit
import WidgetKit
import SwiftUI

struct TrenLinkLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TrenLinkActivityAttributes.self) { context in
            LockScreenLiveActivityView(context: context)
                .activityBackgroundTint(backgroundTint(for: context.state.accentStyle))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            let accent = liveAccentColor(for: state.accentStyle)
            let rightPill = state.compactRightText.isEmpty ? "\(state.etaMinutes)m · \(state.speedKmh)" : state.compactRightText

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        LineBadgeView(
                            code: state.liveLineCode,
                            hex: state.liveLineHexColor,
                            darkText: state.liveUsesDarkText
                        )
                        VStack(alignment: .leading, spacing: 1) {
                            Text(state.liveServiceTitle)
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.78))
                                .lineLimit(1)
                            Text("#\(state.liveTrainNumber)")
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(state.displayMode == "platform" ? rightPill : "\(state.speedKmh) km/h")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(accent == .purple ? .white : accent)
                        Label(
                            state.inTunnel ? "BLE · Tunnel" : (state.viaBLE ? "BLE Direct" : "Online"),
                            systemImage: "dot.radiowaves.left.and.right"
                        )
                        .font(.caption2.bold())
                        .foregroundStyle(Color(red: 0.56, green: 0.94, blue: 0.72))
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 3) {
                        Text(state.headline.isEmpty ? "Next: \(state.nextStopName)" : state.headline)
                            .font(.headline.bold())
                            .foregroundStyle(state.displayMode == "pa" ? .yellow : .white)
                            .lineLimit(1)
                        Text(state.subheadline.isEmpty ? "In \(state.etaMinutes) min · Doors \(state.doorsSide)" : state.subheadline)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        if state.displayMode == "onboard" {
                            RouteProgressBar(progress: state.progress, accent: accent)
                        }
                        if !state.platformAlert.isEmpty {
                            AlertStrip(
                                icon: "exclamationmark.octagon.fill",
                                text: state.platformAlert,
                                tint: .red
                            )
                        } else if !state.latestPASubtitle.isEmpty {
                            AlertStrip(
                                icon: "captions.bubble.fill",
                                text: state.latestPASubtitle,
                                tint: .yellow
                            )
                        } else if state.ltvActive {
                            AlertStrip(
                                icon: "exclamationmark.triangle.fill",
                                text: "Adif TSR \(state.ltvLimitKmh) km/h (+\(state.delayMinutes) min) · \(state.ltvReason)",
                                tint: .orange
                            )
                        }
                    }
                }
            } compactLeading: {
                HStack(spacing: 4) {
                    LineBadgeView(
                        code: state.liveLineCode,
                        hex: state.liveLineHexColor,
                        darkText: state.liveUsesDarkText,
                        compact: true
                    )
                    if state.accentStyle == "red" {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(.red)
                    } else if state.viaBLE {
                        Circle()
                            .fill(Color(red: 0.45, green: 0.95, blue: 0.65))
                            .frame(width: 6, height: 6)
                    }
                }
            } compactTrailing: {
                Text(rightPill)
                    .font(.caption2.bold().monospacedDigit())
                    .foregroundStyle(compactTextColor(for: state.accentStyle))
                    .padding(.horizontal, 4)
            } minimal: {
                if state.accentStyle == "red" {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                } else {
                    Text(state.liveLineCode)
                        .font(.caption2.bold())
                        .foregroundStyle(Color(widgetHex: state.liveLineHexColor))
                }
            }
            .keylineTint(liveAccentColor(for: state.accentStyle))
        }
    }
}

private struct LockScreenLiveActivityView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    let context: ActivityViewContext<TrenLinkActivityAttributes>

    private var state: TrenLinkActivityAttributes.ContentState {
        context.state
    }

    private var accent: Color {
        liveAccentColor(for: state.accentStyle)
    }

    private var isSpanishMode: Bool {
        state.liveServiceTitle.contains("MZA") || state.liveServiceTitle.contains("AVE 02076")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Top bar: official line badge, destination, and BLE/Tunnel pill
            HStack(spacing: 8) {
                LineBadgeView(
                    code: state.liveLineCode,
                    hex: state.liveLineHexColor,
                    darkText: state.liveUsesDarkText
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.liveDestination)
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(state.liveServiceTitle) · #\(state.liveTrainNumber)")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                    Text(state.inTunnel ? "BLE · TUNNEL" : (state.viaBLE ? "BLE DIRECT" : "ONLINE"))
                }
                .font(.system(size: 10, weight: .bold))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    (state.accentStyle == "red" ? Color.red : Color(red: 0.09, green: 0.58, blue: 0.32))
                        .opacity(isLuminanceReduced ? 0.22 : 0.42),
                    in: Capsule()
                )
                .foregroundStyle(state.accentStyle == "red" ? Color(red: 1, green: 0.72, blue: 0.72) : Color(red: 0.62, green: 0.98, blue: 0.78))
            }

            if state.displayMode == "pa" {
                // High-contrast PA Live Subtitles layout on Lock Screen & Always-On Display
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "captions.bubble.fill")
                            .foregroundStyle(.yellow)
                        Text(state.headline.isEmpty ? "LIVE PA CAPTION" : state.headline)
                            .font(.caption2.bold())
                            .foregroundStyle(.yellow)
                        Spacer()
                        Text(state.subheadline)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    Text(state.latestPASubtitle.isEmpty ? state.platformAlert : state.latestPASubtitle)
                        .font(.callout.bold())
                        .foregroundStyle(.yellow)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(isLuminanceReduced ? 0.85 : 0.55), in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.yellow.opacity(isLuminanceReduced ? 0.5 : 0.75), lineWidth: 1.2)
                )
            } else if state.displayMode == "platform" {
                // Platform Verification / Track Change Hero
                HStack(spacing: 10) {
                    Image(systemName: state.accentStyle == "red" ? "exclamationmark.octagon.fill" : "checkmark.seal.fill")
                        .font(.title2)
                        .foregroundStyle(state.accentStyle == "red" ? Color(red: 1, green: 0.42, blue: 0.42) : Color(red: 0.42, green: 0.96, blue: 0.65))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(state.headline)
                            .font(.headline.bold())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(state.subheadline)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.86))
                            .lineLimit(2)
                    }
                    Spacer()
                }
            } else {
                // Onboard Telemetry + Animated Route Progress
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isSpanishMode ? "PRÓXIMA PARADA" : "NEXT STOP")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white.opacity(0.62))
                        Text(state.nextStopName)
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("\(state.etaMinutes) min")
                                .font(.title3.bold().monospacedDigit())
                                .foregroundStyle(.white)
                            Text("\(state.speedKmh) km/h")
                                .font(.caption.bold().monospacedDigit())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(accent.opacity(isLuminanceReduced ? 0.25 : 0.4), in: Capsule())
                                .foregroundStyle(.white)
                        }
                        if state.doorsSide.isEmpty {
                            Text(state.subheadline)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.82))
                                .lineLimit(1)
                        } else {
                            Text("Doors \(state.doorsSide)" + (state.delayMinutes > 0 ? " · +\(state.delayMinutes) min" : " · On time"))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.82))
                        }
                    }
                }

                RouteProgressBar(progress: state.progress, accent: accent)
            }

            if !state.platformAlert.isEmpty && state.displayMode != "pa" {
                AlertStrip(icon: "arrow.triangle.branch", text: state.platformAlert, tint: .red)
            } else if !state.latestPASubtitle.isEmpty && state.displayMode != "pa" {
                AlertStrip(icon: "captions.bubble.fill", text: state.latestPASubtitle, tint: .yellow)
            } else if state.ltvActive && state.displayMode == "onboard" {
                AlertStrip(
                    icon: "exclamationmark.triangle.fill",
                    text: "Adif TSR \(state.ltvLimitKmh) km/h (+\(state.delayMinutes) min) · \(state.ltvReason)",
                    tint: .orange
                )
            }
        }
        .padding(14)
        .background(
            isLuminanceReduced
                ? AnyShapeStyle(Color.black)
                : AnyShapeStyle(lockScreenGradient(for: state.accentStyle))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(accent.opacity(isLuminanceReduced ? 0.45 : 0.0), lineWidth: 1)
        )
    }
}

private struct RouteProgressBar: View {
    let progress: Double
    let accent: Color

    private var clamped: Double {
        min(1.0, max(0.05, progress))
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let markerX = max(10, min(width - 10, width * clamped))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.18))
                    .frame(height: 5)
                Capsule()
                    .fill(accent == .purple ? Color(red: 0.85, green: 0.45, blue: 0.92) : accent)
                    .frame(width: markerX, height: 5)
                Image(systemName: "tram.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(4)
                    .background(accent, in: Circle())
                    .offset(x: markerX - 10)
            }
        }
        .frame(height: 18)
    }
}

private struct AlertStrip: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .foregroundStyle(tint)
            Text(text)
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .lineLimit(2)
        }
        .padding(7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.24), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct LineBadgeView: View {
    let code: String
    let hex: String
    let darkText: Bool
    var compact: Bool = false

    var body: some View {
        Text(code)
            .font(compact ? .caption2.bold() : .caption.bold())
            .foregroundStyle(darkText ? Color.black : Color.white)
            .padding(.horizontal, compact ? 6 : 8)
            .padding(.vertical, compact ? 2 : 4)
            .background(Color(widgetHex: hex), in: RoundedRectangle(cornerRadius: 6))
    }
}

private func liveAccentColor(for style: String) -> Color {
    switch style {
    case "green": return Color(red: 14 / 255, green: 165 / 255, blue: 90 / 255)
    case "amber": return Color.orange
    case "red": return Color(red: 235 / 255, green: 55 / 255, blue: 55 / 255)
    default: return Color(red: 162 / 255, green: 34 / 255, blue: 150 / 255)
    }
}

private func compactTextColor(for style: String) -> Color {
    switch style {
    case "green": return Color(red: 0.56, green: 0.96, blue: 0.72)
    case "amber": return Color.orange
    case "red": return Color(red: 1.0, green: 0.45, blue: 0.45)
    default: return .white
    }
}

private func backgroundTint(for style: String) -> Color {
    switch style {
    case "red": return Color(red: 0.24, green: 0.03, blue: 0.05)
    case "green": return Color(red: 0.03, green: 0.18, blue: 0.10)
    case "amber": return Color(red: 0.20, green: 0.11, blue: 0.02)
    default: return Color(red: 0.16, green: 0.03, blue: 0.18)
    }
}

private func lockScreenGradient(for style: String) -> LinearGradient {
    switch style {
    case "red":
        return LinearGradient(
            colors: [Color(red: 0.28, green: 0.03, blue: 0.06), Color(red: 0.15, green: 0.02, blue: 0.04)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    case "green":
        return LinearGradient(
            colors: [Color(red: 0.03, green: 0.20, blue: 0.11), Color(red: 0.02, green: 0.11, blue: 0.07)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    case "amber":
        return LinearGradient(
            colors: [Color(red: 0.22, green: 0.12, blue: 0.02), Color(red: 0.12, green: 0.06, blue: 0.02)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    default:
        return LinearGradient(
            colors: [Color(red: 0.23, green: 0.04, blue: 0.25), Color(red: 0.11, green: 0.02, blue: 0.14)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private extension Color {
    init(widgetHex hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
