import ActivityKit
import WidgetKit
import SwiftUI

private let avePurple = Color(red: 91 / 255, green: 6 / 255, blue: 75 / 255)

struct TrenLinkLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TrenLinkActivityAttributes.self) { context in
            LockScreenLiveView(state: context.state)
                .activityBackgroundTint(avePurple)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    AVEBadge()
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.compactText)
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(state.isDelayed ? .orange : .white)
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
                        ProgressTrackBar(progress: state.progress)
                        if !state.announcement.isEmpty {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "megaphone.fill")
                                    .font(.caption2)
                                    .foregroundStyle(state.isDelayed ? .orange : .white)
                                    .padding(.top, 2)
                                Text(state.announcement)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
            } compactLeading: {
                AVEBadge(compact: true)
            } compactTrailing: {
                Text(state.compactText)
                    .font(.caption2.bold().monospacedDigit())
                    .foregroundStyle(state.isDelayed ? .orange : .white)
            } minimal: {
                Text("AVE")
                    .font(.caption2.bold())
                    .foregroundStyle(.white)
            }
            .keylineTint(avePurple)
        }
    }
}

private struct LockScreenLiveView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    let state: TrenLinkActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AVEBadge()
                Text("AVE Madrid → Granada · Demo")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.84))
                    .lineLimit(1)
                Spacer()
                if state.isDelayed {
                    Text("+8 min")
                        .font(.caption.bold().monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.92), in: Capsule())
                        .foregroundStyle(.black)
                }
                Text("\(state.speedKmh) km/h")
                    .font(.caption.bold().monospacedDigit())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.16), in: Capsule())
                    .foregroundStyle(.white)
            }

            Text(state.title)
                .font(.title3.bold())
                .foregroundStyle(.white)
                .lineLimit(1)

            Text(state.summary)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(2)

            ProgressTrackBar(progress: state.progress)

            if !state.announcement.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "megaphone.fill")
                        .font(.caption)
                        .foregroundStyle(state.isDelayed ? .orange : .white)
                        .padding(.top, 1)
                    Text(state.announcement)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(8)
                .background(
                    Color.black.opacity(isLuminanceReduced ? 0.72 : 0.32),
                    in: RoundedRectangle(cornerRadius: 8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(state.isDelayed ? Color.orange.opacity(0.75) : Color.clear, lineWidth: 1)
                )
            }
        }
        .padding(14)
        .background(isLuminanceReduced ? Color.black : avePurple)
    }
}

private struct ProgressTrackBar: View {
    let progress: Double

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
                    .fill(avePurple)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                    .offset(x: x - 7)
            }
        }
        .frame(height: 14)
    }
}

private struct AVEBadge: View {
    var compact: Bool = false

    var body: some View {
        Text("AVE")
            .font(compact ? .caption2.bold() : .caption.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 5 : 7)
            .padding(.vertical, compact ? 2 : 3)
            .background(avePurple, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
    }
}
