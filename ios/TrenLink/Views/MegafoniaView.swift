import SwiftUI
import TrenLinkCore

struct MegafoniaView: View {
    @Environment(TrenLinkStore.self) private var store
    @Binding var showFullScreenSubtitles: Bool

    var body: some View {
        @Bindable var bindableStore = store
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Real-time PA captions")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                Text("Whisper transcription + translator broadcast over BLE beacons")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                            Spacer()
                            Button {
                                showFullScreenSubtitles = true
                            } label: {
                                Label("Full Screen", systemImage: "arrow.up.left.and.arrow.down.right")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(Color.white, in: Capsule())
                                    .foregroundStyle(RenfeTheme.renfePurple)
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(AppLanguage.allCases) { lang in
                                    let selected = store.selectedLanguage == lang
                                    Button {
                                        store.selectedLanguage = lang
                                    } label: {
                                        Text("\(lang.flag) \(lang.displayName)")
                                            .font(.caption.bold())
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(selected ? Color.white : Color.white.opacity(0.18), in: Capsule())
                                            .foregroundStyle(selected ? RenfeTheme.renfePurple : .white)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(16)
                    .background(RenfeTheme.headerGradient)

                    if let latest = store.announcements.first {
                        LatestPACard(
                            announcement: latest,
                            language: store.selectedLanguage,
                            scale: store.subtitleFontScale,
                            highContrast: store.highContrastSubtitles,
                            onSpeak: {
                                store.feedback.speak(latest.text(for: store.selectedLanguage), language: store.selectedLanguage)
                            }
                        )
                        .padding(.horizontal, 16)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Accessibility preferences")
                            .font(.headline)

                        VStack(spacing: 10) {
                            Toggle("Auto-read announcements aloud (TTS)", isOn: $bindableStore.autoSpeakPA)
                            Toggle("High-contrast captions", isOn: $bindableStore.highContrastSubtitles)
                            Toggle("Haptic feedback on new announcement", isOn: $bindableStore.hapticsEnabled)
                            HStack {
                                Text("Caption size")
                                Spacer()
                                Slider(value: $bindableStore.subtitleFontScale, in: 0.9...1.6, step: 0.1)
                                    .frame(width: 150)
                            }
                        }
                        .font(.subheadline)
                        .padding(14)
                        .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .padding(.horizontal, 16)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Test BLE PA announcements")
                            .font(.headline)
                        HStack(spacing: 8) {
                            Button("Track Change") {
                                store.receivePA(DemoScenarios.trackChangePA(), fromRealBLE: false)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(RenfeTheme.dangerRed)

                            Button("Tunnel TSR") {
                                store.receivePA(DemoScenarios.ltvTunnelPA(), fromRealBLE: false)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(RenfeTheme.warningAmber)

                            Button("Next Stop") {
                                store.receivePA(DemoScenarios.nextStopSolPA(), fromRealBLE: false)
                            }
                            .buttonStyle(.bordered)
                        }
                        .font(.caption.bold())
                    }
                    .padding(.horizontal, 16)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Announcement history")
                            .font(.headline)
                        ForEach(store.announcements) { item in
                            PAHistoryRow(
                                announcement: item,
                                language: store.selectedLanguage,
                                onSpeak: {
                                    store.feedback.speak(item.text(for: store.selectedLanguage), language: store.selectedLanguage)
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 24)
            }
            .background(RenfeTheme.groupedBackground)
            .navigationTitle("Live PA")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct LatestPACard: View {
    let announcement: PAAnnouncement
    let language: AppLanguage
    let scale: Double
    let highContrast: Bool
    let onSpeak: () -> Void

    private var urgencyColor: Color {
        switch announcement.urgency {
        case .critical: return RenfeTheme.dangerRed
        case .warning: return RenfeTheme.warningAmber
        case .info: return RenfeTheme.renfePurple
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(announcement.stationOrTrainLabel, systemImage: "waveform")
                    .font(.caption.bold())
                    .foregroundStyle(highContrast ? .yellow : urgencyColor)
                Spacer()
                Text("Confidence \(Int(announcement.confidence * 100))%")
                    .font(.caption2)
                    .foregroundStyle(highContrast ? .white.opacity(0.75) : .secondary)
            }

            Text(announcement.text(for: language))
                .font(.system(size: 19 * scale, weight: .semibold))
                .foregroundStyle(highContrast ? .yellow : .primary)
                .fixedSize(horizontal: false, vertical: true)

            if language != .es {
                Text("Original ES: \(announcement.textEs)")
                    .font(.caption)
                    .foregroundStyle(highContrast ? .white.opacity(0.75) : .secondary)
            }

            HStack {
                Text(announcement.source)
                    .font(.caption2)
                    .foregroundStyle(highContrast ? .white.opacity(0.7) : .secondary)
                Spacer()
                Button(action: onSpeak) {
                    Label("Listen in \(language.shortCode)", systemImage: "speaker.wave.2.fill")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .tint(highContrast ? .yellow : RenfeTheme.renfePurple)
            }
        }
        .padding(16)
        .background(highContrast ? Color.black : RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(urgencyColor.opacity(0.6), lineWidth: 1.5)
        )
    }
}

private struct PAHistoryRow: View {
    let announcement: PAAnnouncement
    let language: AppLanguage
    let onSpeak: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: announcement.urgency == .critical ? "exclamationmark.triangle.fill" : "captions.bubble")
                .foregroundStyle(announcement.urgency == .critical ? RenfeTheme.dangerRed : RenfeTheme.renfePurple)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(announcement.source)
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(Date(timeIntervalSince1970: announcement.timestamp), style: .time)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text(announcement.text(for: language))
                    .font(.subheadline)
            }
            Button(action: onSpeak) {
                Image(systemName: "speaker.wave.2")
                    .foregroundStyle(RenfeTheme.renfePurple)
            }
        }
        .padding(12)
        .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct FullScreenSubtitlesView: View {
    @Environment(TrenLinkStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Label("LIVE BLE PA CAPTIONS", systemImage: "captions.bubble.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.yellow)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }

                Spacer()

                if let latest = store.announcements.first {
                    Text(latest.source)
                        .font(.subheadline.bold())
                        .foregroundStyle(.white.opacity(0.7))

                    Text(latest.text(for: store.selectedLanguage))
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(.yellow)
                        .minimumScaleFactor(0.6)

                    if store.selectedLanguage != .es {
                        Text(latest.textEs)
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }

                Spacer()

                HStack {
                    Picker("Language", selection: Binding(
                        get: { store.selectedLanguage },
                        set: { store.selectedLanguage = $0 }
                    )) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text("\(lang.flag) \(lang.shortCode)").tag(lang)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.yellow)

                    Spacer()

                    if let latest = store.announcements.first {
                        Button {
                            store.feedback.speak(latest.text(for: store.selectedLanguage), language: store.selectedLanguage)
                        } label: {
                            Label("Read aloud", systemImage: "speaker.wave.3.fill")
                                .font(.headline)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color.yellow, in: Capsule())
                                .foregroundStyle(.black)
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}
