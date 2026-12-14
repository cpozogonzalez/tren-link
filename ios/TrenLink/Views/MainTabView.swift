import SwiftUI
import TrenLinkCore

struct MainTabView: View {
    @Environment(TrenLinkStore.self) private var store
    @State private var selectedTab: Int = 0
    @State private var showFullScreenSubtitles: Bool = false

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                CercaniasRootView()
                    .tabItem {
                        Label("Cercanías", systemImage: "tram.fill")
                    }
                    .tag(0)

                EnRutaRootView()
                    .tabItem {
                        Label("En ruta", systemImage: "train.side.front.car")
                    }
                    .tag(1)

                MegafoniaView(showFullScreenSubtitles: $showFullScreenSubtitles)
                    .tabItem {
                        Label("Megafonía", systemImage: "captions.bubble.fill")
                    }
                    .badge(store.unreadPACount > 0 ? store.unreadPACount : 0)
                    .tag(2)

                BLELabView()
                    .tabItem {
                        Label("BLE · Lab", systemImage: "dot.radiowaves.left.and.right")
                    }
                    .badge(store.bleCentral.picoPacketsReceived > 0 || store.isOnboardBLELive ? "BLE" : nil)
                    .tag(3)
            }
            .tint(selectedTab == 0 ? CercaniasStyle.red : EnRutaStyle.purple)
            .onChange(of: selectedTab) { _, newValue in
                if newValue == 2 {
                    store.markPAAsRead()
                }
            }

            if let floatingPA = store.activeFloatingPA {
                FloatingPASubtitleBanner(
                    announcement: floatingPA,
                    language: store.selectedLanguage,
                    onTap: {
                        store.dismissFloatingPA()
                        selectedTab = 2
                    },
                    onDismiss: {
                        store.dismissFloatingPA()
                    }
                )
                .padding(.horizontal, 12)
                .padding(.top, 4)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: store.activeFloatingPA?.id)
        .fullScreenCover(isPresented: $showFullScreenSubtitles) {
            FullScreenSubtitlesView()
                .environment(store)
        }
    }
}

private struct FloatingPASubtitleBanner: View {
    let announcement: PAAnnouncement
    let language: AppLanguage
    let onTap: () -> Void
    let onDismiss: () -> Void

    private var accent: Color {
        switch announcement.urgency {
        case .critical: return RenfeTheme.dangerRed
        case .warning: return RenfeTheme.warningAmber
        case .info: return EnRutaStyle.purple
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "captions.bubble.fill")
                    .foregroundStyle(accent)
                Text("MEGAFONÍA BLE · \(language.shortCode)")
                    .font(.caption2.bold())
                    .foregroundStyle(accent)
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
            Text(announcement.text(for: language))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
        }
        .padding(12)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(accent.opacity(0.45), lineWidth: 1.5)
        )
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .onTapGesture(perform: onTap)
    }
}
