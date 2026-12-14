import ActivityKit
import WidgetKit
import SwiftUI

struct TrenLinkLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TrenLinkActivityAttributes.self) { context in
            LockScreenLiveView(state: context.state)
                .activityBackgroundTint(backgroundTint(for: context.state))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            let accent = Color(widgetHex: state.lineHexColor)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    LineBadge(
                        code: state.lineCode,
                        hex: state.lineHexColor,
                        darkText: state.usesDarkText
                    )
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.compactText)
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(state.isWarning ? .orange : .white)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(state.title)
                            .font(.headline.bold())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(state.summary)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        if state.mode == "ave_enruta" || state.mode == "cercanias_ride" {
                            ProgressTrackBar(progress: state.progress, tint: accent)
                        }
                        if !state.announcement.isEmpty {
                            Text(state.announcement)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            } compactLeading: {
                LineBadge(
                    code: state.lineCode,
                    hex: state.lineHexColor,
                    darkText: state.usesDarkText,
                    compact: true
                )
            } compactTrailing: {
                Text(state.compactText)
                    .font(.caption2.bold().monospacedDigit())
                    .foregroundStyle(state.isWarning ? .orange : .white)
            } minimal: {
                Text(state.lineCode)
                    .font(.caption2.bold())
                    .foregroundStyle(accent)
            }
            .keylineTint(accent)
        }
    }
}

private struct LockScreenLiveView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    let state: TrenLinkActivityAttributes.ContentState

    private var accent: Color {
        Color(widgetHex: state.lineHexColor)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                LineBadge(
                    code: state.lineCode,
                    hex: state.lineHexColor,
                    darkText: state.usesDarkText
                )
                Text(state.serviceTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.84))
                    .lineLimit(1)
                Spacer()
                if state.mode == "cercanias_ride" || state.mode == "ave_enruta" {
                    Text("\(state.speedKmh) km/h")
                        .font(.caption.bold().monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.16), in: Capsule())
                        .foregroundStyle(.white)
                } else {
                    Text(state.compactText)
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                }
            }

            Text(state.title)
                .font(.title3.bold())
                .foregroundStyle(.white)
                .lineLimit(1)

            Text(state.summary)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(2)

            if state.mode == "ave_enruta" || state.mode == "cercanias_ride" {
                ProgressTrackBar(progress: state.progress, tint: accent)
            }

            if !state.announcement.isEmpty {
                Text(state.announcement)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(isLuminanceReduced ? 0.7 : 0.3), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(14)
        .background(isLuminanceReduced ? Color.black : backgroundTint(for: state))
    }
}

private struct ProgressTrackBar: View {
    let progress: Double
    let tint: Color

    var body: some View {
        let clamped = min(1.0, max(0.03, progress))
        GeometryReader { geo in
            let x = max(8, min(geo.size.width - 8, geo.size.width * clamped))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.22))
                    .frame(height: 4)
                Capsule()
                    .fill(Color.white)
                    .frame(width: x, height: 4)
                Circle()
                    .fill(tint)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                    .offset(x: x - 7)
            }
        }
        .frame(height: 14)
    }
}

private struct LineBadge: View {
    let code: String
    let hex: String
    let darkText: Bool
    var compact: Bool = false

    var body: some View {
        Text(code)
            .font(compact ? .caption2.bold() : .caption.bold())
            .foregroundStyle(darkText ? Color.black : Color.white)
            .padding(.horizontal, compact ? 5 : 7)
            .padding(.vertical, compact ? 2 : 3)
            .background(Color(widgetHex: hex), in: RoundedRectangle(cornerRadius: 6))
    }
}

private func backgroundTint(for state: TrenLinkActivityAttributes.ContentState) -> Color {
    if state.mode == "ave_enruta" {
        return Color(red: 91 / 255, green: 6 / 255, blue: 75 / 255)
    }
    if state.isSignalLost {
        return Color(red: 55 / 255, green: 55 / 255, blue: 60 / 255)
    }
    if state.isPositive {
        return Color(red: 0 / 255, green: 96 / 255, blue: 66 / 255)
    }
    if state.isWarning {
        return Color(red: 155 / 255, green: 24 / 255, blue: 28 / 255)
    }
    return Color(red: 18 / 255, green: 22 / 255, blue: 32 / 255)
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
