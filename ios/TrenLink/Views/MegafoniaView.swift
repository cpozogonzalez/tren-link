import SwiftUI
import TrenLinkCore

struct MegafoniaView: View {
    @Environment(TrenLinkStore.self) private var store
    @Binding var showFullScreenSubtitles: Bool

    private var orderedLanguages: [AppLanguage] {
        let pico = AppLanguage.picoLanguages
        let extras = AppLanguage.allCases.filter { !pico.contains($0) }
        return pico + extras
    }

    var body: some View {
        @Bindable var bindableStore = store
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.selectedLanguage.paTitle)
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                Text("Whisper + Qwen + NLLB · Pico 2 W BLE v2")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                            Spacer()
                            Button {
                                showFullScreenSubtitles = true
                            } label: {
                                Label("Pantalla completa", systemImage: "arrow.up.left.and.arrow.down.right")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(Color.white, in: Capsule())
                                    .foregroundStyle(EnRutaStyle.purple)
                            }
                        }

                        HStack(spacing: 8) {
                            Image(systemName: "dot.radiowaves.left.and.right")
                                .font(.caption.bold())
                            Text(store.bleCentral.picoStatusText)
                                .font(.caption.bold())
                            Spacer()
                            Button(store.bleCentral.isScanning ? "Parar" : "Escuchar BLE") {
                                if store.bleCentral.isScanning {
                                    store.bleCentral.stopScanning()
                                } else {
                                    store.bleCentral.startScanning()
                                }
                            }
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.22), in: Capsule())
                        }
                        .foregroundStyle(.white)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(orderedLanguages) { lang in
                                    let selected = store.selectedLanguage == lang
                                    Button {
                                        store.selectedLanguage = lang
                                    } label: {
                                        Text("\(lang.flag) \(lang.displayName)")
                                            .font(.caption.bold())
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(selected ? Color.white : Color.white.opacity(0.18), in: Capsule())
                                            .foregroundStyle(selected ? EnRutaStyle.purple : .white)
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
                        Text("Accesibilidad y subtítulos")
                            .font(.headline)

                        VStack(spacing: 10) {
                            Toggle("Lectura automática en voz alta (TTS)", isOn: $bindableStore.autoSpeakPA)
                            Toggle("Subtítulos de alto contraste", isOn: $bindableStore.highContrastSubtitles)
                            Toggle("Vibración háptica al recibir aviso", isOn: $bindableStore.hapticsEnabled)
                            HStack {
                                Text("Tamaño de texto")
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
                        Text("Probar megafonía BLE")
                            .font(.headline)

                        Button {
                            store.bleCentral.injectSimulatedPicoPA(translations: [
                                "es": "Atención, viajeros del AVE 02076 con destino Granada: la cafetería del coche 4 permanecerá abierta durante todo el trayecto.",
                                "en": "Attention AVE 02076 passengers to Granada: the café car in coach 4 will remain open throughout the journey.",
                                "fr": "Attention voyageurs de l’AVE 02076 pour Grenade : la voiture-bar en voiture 4 restera ouverte pendant tout le trajet.",
                                "ca": "Atenció, viatgers de l’AVE 02076 amb destinació a Granada: la cafeteria del cotxe 4 romandrà oberta durant tot el trajecte.",
                                "eu": "Adi Granada helmuga duen AVE 02076ko bidaiariak: 4. bagoiko kafetegia irekita egongo da ibilbide osoan.",
                                "gl": "Atención, viaxeiros do AVE 02076 con destino a Granada: a cafetería do coche 4 permanecerá aberta durante todo o traxecto."
                            ])
                        } label: {
                            Label("Simular paquete Pico 2 W (6 idiomas zlib)", systemImage: "cpu")
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(EnRutaStyle.purple)

                        HStack(spacing: 8) {
                            Button("Cambio de vía") {
                                store.receivePA(DemoScenarios.trackChangePA(), fromRealBLE: false)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(RenfeTheme.dangerRed)

                            Button("Obras túnel") {
                                store.receivePA(DemoScenarios.ltvTunnelPA(), fromRealBLE: false)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(RenfeTheme.warningAmber)

                            Button("Próx. parada") {
                                store.receivePA(DemoScenarios.nextStopSolPA(), fromRealBLE: false)
                            }
                            .buttonStyle(.bordered)
                        }
                        .font(.caption.bold())
                    }
                    .padding(.horizontal, 16)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Historial de avisos")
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
            .navigationTitle("Megafonía")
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
        case .info: return EnRutaStyle.purple
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(announcement.stationOrTrainLabel, systemImage: "waveform")
                    .font(.caption.bold())
                    .foregroundStyle(highContrast ? .yellow : urgencyColor)
                Spacer()
                Text("Confianza \(Int(announcement.confidence * 100))%")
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
                    Label("Escuchar en \(language.shortCode)", systemImage: "speaker.wave.2.fill")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .tint(highContrast ? .yellow : EnRutaStyle.purple)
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
                .foregroundStyle(announcement.urgency == .critical ? RenfeTheme.dangerRed : EnRutaStyle.purple)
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
                    .foregroundStyle(EnRutaStyle.purple)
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
                    Label("MEGAFONÍA BLE EN VIVO", systemImage: "captions.bubble.fill")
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
                    Picker("Idioma", selection: Binding(
                        get: { store.selectedLanguage },
                        set: { store.selectedLanguage = $0 }
                    )) {
                        ForEach(AppLanguage.picoLanguages) { lang in
                            Text("\(lang.flag) \(lang.displayName)").tag(lang)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.yellow)

                    Spacer()

                    if let latest = store.announcements.first {
                        Button {
                            store.feedback.speak(latest.text(for: store.selectedLanguage), language: store.selectedLanguage)
                        } label: {
                            Label("Leer en voz alta", systemImage: "speaker.wave.3.fill")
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
