import ActivityKit
import WidgetKit
import SwiftUI

struct TrenLinkLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TrenLinkActivityAttributes.self) { context in
            LockScreenLiveActivityView(context: context)
                .activityBackgroundTint(Color(red: 0.16, green: 0.03, blue: 0.18))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        LineBadgeView(
                            code: context.attributes.lineCode,
                            hex: context.attributes.lineHexColor,
                            darkText: context.attributes.usesDarkText
                        )
                        VStack(alignment: .leading, spacing: 1) {
                            Text(context.attributes.serviceTitle)
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.75))
                            Text("#\(context.attributes.trainNumber)")
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(context.state.speedKmh) km/h")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(context.state.ltvActive ? Color.orange : Color.white)
                        Label(
                            context.state.inTunnel ? "BLE · Tunnel" : (context.state.viaBLE ? "BLE Direct" : "Online"),
                            systemImage: "dot.radiowaves.left.and.right"
                        )
                        .font(.caption2.bold())
                        .foregroundStyle(Color(red: 0.56, green: 0.94, blue: 0.72))
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text("Next: \(context.state.nextStopName)")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("In \(context.state.etaMinutes) min · Doors \(context.state.doorsSide)")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if !context.state.latestPASubtitle.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "captions.bubble.fill")
                                .foregroundStyle(.yellow)
                            Text(context.state.latestPASubtitle)
                                .font(.caption2)
                                .foregroundStyle(.white)
                                .lineLimit(2)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    } else if context.state.ltvActive {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text("Adif TSR \(context.state.ltvLimitKmh) km/h · +\(context.state.delayMinutes) min: \(context.state.ltvReason)")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.9))
                                .lineLimit(2)
                        }
                    }
                }
            } compactLeading: {
                LineBadgeView(
                    code: context.attributes.lineCode,
                    hex: context.attributes.lineHexColor,
                    darkText: context.attributes.usesDarkText,
                    compact: true
                )
            } compactTrailing: {
                Text("\(context.state.etaMinutes)m · \(context.state.speedKmh)")
                    .font(.caption2.bold().monospacedDigit())
                    .foregroundStyle(context.state.ltvActive ? .orange : .white)
            } minimal: {
                Text("\(context.state.etaMinutes)m")
                    .font(.caption2.bold().monospacedDigit())
            }
            .keylineTint(Color(red: 0.45, green: 0.04, blue: 0.42))
        }
    }
}

private struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<TrenLinkActivityAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                LineBadgeView(
                    code: context.attributes.lineCode,
                    hex: context.attributes.lineHexColor,
                    darkText: context.attributes.usesDarkText
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text(context.attributes.destination)
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(context.attributes.serviceTitle) · Train \(context.attributes.trainNumber)")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.72))
                }
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                    Text(context.state.inTunnel ? "BLE Tunnel" : (context.state.viaBLE ? "BLE" : "Online"))
                }
                .font(.caption2.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(red: 0.09, green: 0.54, blue: 0.30).opacity(0.35), in: Capsule())
                .foregroundStyle(Color(red: 0.62, green: 0.96, blue: 0.76))
            }

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("NEXT STOP")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                    Text(context.state.nextStopName)
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(context.state.etaMinutes) min")
                        .font(.title3.bold().monospacedDigit())
                        .foregroundStyle(.white)
                    Text("\(context.state.speedKmh) km/h · Doors \(context.state.doorsSide)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.8))
                }
            }

            if !context.state.platformAlert.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.branch")
                        .foregroundStyle(.red)
                    Text(context.state.platformAlert)
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .lineLimit(2)
                }
                .padding(7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.28), in: RoundedRectangle(cornerRadius: 8))
            } else if !context.state.latestPASubtitle.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "captions.bubble.fill")
                        .foregroundStyle(.yellow)
                    Text(context.state.latestPASubtitle)
                        .font(.caption)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                }
                .padding(7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            } else if context.state.ltvActive {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Adif TSR \(context.state.ltvLimitKmh) km/h (+\(context.state.delayMinutes) min) · \(context.state.ltvReason)")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(2)
                }
                .padding(7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.24), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(14)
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
