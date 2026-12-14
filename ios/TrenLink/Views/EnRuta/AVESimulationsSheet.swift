import SwiftUI
import UIKit
import TrenLinkCore

/// Dedicated Simulation Center designed for Live Activity, Dynamic Island, and Lock Screen notification demos
/// (allows testing and App Store review without physical Raspberry Pi Pico 2 W hardware).
struct AVESimulationsSheet: View {
    @Environment(TrenLinkStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SimulationStatusPanel()
                    SimulationLockScreenPanel()
                    SimulationAutoDemoPanel()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Escenarios de Live Update y avisos")
                            .font(EnRutaStyle.font(17, bold: true))
                            .foregroundStyle(EnRutaStyle.ink)
                            .padding(.top, 4)

                        ForEach(AVESimulationCatalog.scenarios) { scenario in
                            SimulationScenarioCard(scenario: scenario)
                        }
                    }

                    SimulationQuickControlsPanel()

                    if let feedback = store.lastSimulationFeedback {
                        Text(feedback)
                            .font(EnRutaStyle.font(13, medium: true))
                            .foregroundStyle(EnRutaStyle.purple)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(16)
            }
            .background(EnRutaStyle.paper.ignoresSafeArea())
            .navigationTitle("Simulaciones · Demo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        dismiss()
                    }
                    .font(EnRutaStyle.font(15, medium: true))
                    .foregroundStyle(EnRutaStyle.purple)
                }
            }
            .task {
                await store.refreshPermissions()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task {
                        await store.refreshPermissions()
                    }
                }
            }
        }
    }
}

private struct SimulationStatusPanel: View {
    @Environment(TrenLinkStore.self) private var store
    @Environment(\.openURL) private var openURL

    var body: some View {
        @Bindable var bindableStore = store

        AVEPanel {
            Text("Estado de Live Update y notificaciones")
                .font(EnRutaStyle.font(16, bold: true))
                .foregroundStyle(EnRutaStyle.ink)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Live Activity · Dynamic Island")
                        .font(EnRutaStyle.font(13, medium: true))
                        .foregroundStyle(EnRutaStyle.muted)
                    Text(store.liveActivity.statusMessage)
                        .font(EnRutaStyle.font(14, bold: true))
                        .foregroundStyle(liveStatusColor)
                }
                Spacer()
                if store.liveActivity.state == .disabledBySystem {
                    SmallActionPill(title: "Ajustes", filled: false) {
                        openAppSettings()
                    }
                } else {
                    SmallActionPill(
                        title: store.enRuta.liveEnabled ? "Detener" : "Activar",
                        filled: !store.enRuta.liveEnabled
                    ) {
                        store.enRuta.toggleLiveActivity()
                    }
                }
            }

            Divider().background(EnRutaStyle.line)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notificaciones del sistema")
                        .font(EnRutaStyle.font(13, medium: true))
                        .foregroundStyle(EnRutaStyle.muted)
                    Text(store.notifications.statusLabel)
                        .font(EnRutaStyle.font(14, bold: true))
                        .foregroundStyle(store.notifications.isAuthorized ? EnRutaStyle.onTimeText : EnRutaStyle.delayText)
                }
                Spacer()
                if store.notifications.authorizationStatus == .notDetermined {
                    SmallActionPill(title: "Permitir", filled: true) {
                        Task {
                            _ = await store.notifications.requestPermission()
                        }
                    }
                } else if !store.notifications.isAuthorized {
                    SmallActionPill(title: "Ajustes", filled: false) {
                        openAppSettings()
                    }
                }
            }

            Divider().background(EnRutaStyle.line)

            HStack {
                Text("Idioma de avisos")
                    .font(EnRutaStyle.font(14, medium: true))
                    .foregroundStyle(EnRutaStyle.ink)
                Spacer()
                Menu {
                    ForEach(PALanguage.allCases) { lang in
                        Button {
                            bindableStore.selectedLanguage = lang
                        } label: {
                            if store.selectedLanguage == lang {
                                Label(lang.displayName, systemImage: "checkmark")
                            } else {
                                Text(lang.displayName)
                            }
                        }
                    }
                } label: {
                    Text("\(store.selectedLanguage.displayName) ▾")
                        .font(EnRutaStyle.font(14, bold: true))
                        .foregroundStyle(EnRutaStyle.purple)
                }
            }
        }
    }

    private var liveStatusColor: Color {
        switch store.liveActivity.state {
        case .active:
            return EnRutaStyle.onTimeText
        case .inactive:
            return EnRutaStyle.muted
        case .disabledBySystem:
            return EnRutaStyle.delayText
        }
    }

    private func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }
}

private struct SimulationLockScreenPanel: View {
    @Environment(TrenLinkStore.self) private var store

    var body: some View {
        @Bindable var bindableStore = store

        AVEPanel {
            Toggle(isOn: $bindableStore.lockScreenDelayEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Entrega en 5 s (pantalla bloqueada)")
                        .font(EnRutaStyle.font(15, bold: true))
                        .foregroundStyle(EnRutaStyle.ink)
                    Text("Actívalo, pulsa un escenario y bloquea el iPhone para ver el aviso y la Live Activity en la pantalla bloqueada.")
                        .font(EnRutaStyle.font(13))
                        .foregroundStyle(EnRutaStyle.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(EnRutaStyle.purple)

            if store.pendingCountdownSeconds > 0 {
                HStack(spacing: 10) {
                    Image(systemName: "lock.fill")
                        .foregroundStyle(EnRutaStyle.purple)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Enviando en \(store.pendingCountdownSeconds) s · Bloquea el iPhone")
                            .font(EnRutaStyle.font(13, bold: true))
                            .foregroundStyle(EnRutaStyle.purple)
                        if let title = store.pendingScenarioTitle {
                            Text(title)
                                .font(EnRutaStyle.font(12))
                                .foregroundStyle(EnRutaStyle.ink)
                        }
                    }
                    Spacer()
                    Button("Cancelar") {
                        store.cancelPendingSimulation()
                    }
                    .font(EnRutaStyle.font(13, bold: true))
                    .foregroundStyle(EnRutaStyle.purple)
                }
                .padding(10)
                .background(EnRutaStyle.lilac, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }
}

private struct SimulationAutoDemoPanel: View {
    @Environment(TrenLinkStore.self) private var store

    var body: some View {
        AVEPanel {
            HStack {
                Text("Secuencia guiada completa")
                    .font(EnRutaStyle.font(16, bold: true))
                    .foregroundStyle(EnRutaStyle.ink)
                Spacer()
                Text("4 hitos")
                    .font(EnRutaStyle.font(12, bold: true))
                    .foregroundStyle(EnRutaStyle.purple)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(EnRutaStyle.lilac, in: Capsule())
            }

            Text("Encadena automáticamente parada en Córdoba, retraso +8 min por obras, cambio de vía en Antequera AV y llegada a Granada (cada 4,5 s).")
                .font(EnRutaStyle.font(13))
                .foregroundStyle(EnRutaStyle.muted)
                .fixedSize(horizontal: false, vertical: true)

            if let step = store.autoDemoStepText {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(EnRutaStyle.purple)
                    Text(step)
                        .font(EnRutaStyle.font(13, bold: true))
                        .foregroundStyle(EnRutaStyle.purple)
                }
            }

            Button {
                if store.isAutoDemoRunning {
                    store.stopAutoDemoStory()
                } else {
                    store.startAutoDemoStory()
                }
            } label: {
                Text(store.isAutoDemoRunning ? "Detener secuencia automática" : "Iniciar secuencia automática")
                    .font(EnRutaStyle.font(15, bold: true))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(store.isAutoDemoRunning ? EnRutaStyle.delayText : EnRutaStyle.purple, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

private struct SimulationScenarioCard: View {
    @Environment(TrenLinkStore.self) private var store
    let scenario: AVESimulationScenario

    var body: some View {
        let isAlertStyle = scenario.delay > 0 || scenario.isUrgent
        Button {
            store.runSimulation(scenario)
        } label: {
            AVEPanel {
                HStack(spacing: 8) {
                    Image(systemName: scenario.symbolName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isAlertStyle ? EnRutaStyle.delayText : EnRutaStyle.purple)

                    Text(scenario.category.rawValue)
                        .font(EnRutaStyle.font(12, bold: true))
                        .foregroundStyle(isAlertStyle ? EnRutaStyle.delayText : EnRutaStyle.purple)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            isAlertStyle ? EnRutaStyle.delayBg : EnRutaStyle.lilac,
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                        )

                    Spacer()

                    Text(store.lockScreenDelayEnabled ? "En 5 s" : "Simular")
                        .font(EnRutaStyle.font(12, bold: true))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(EnRutaStyle.purple, in: Capsule())
                }

                Text(scenario.title)
                    .font(EnRutaStyle.font(16, bold: true))
                    .foregroundStyle(EnRutaStyle.ink)

                Text(scenario.subtitle)
                    .font(EnRutaStyle.font(13, medium: true))
                    .foregroundStyle(EnRutaStyle.muted)

                Text(scenario.text(for: store.selectedLanguage))
                    .font(EnRutaStyle.font(14))
                    .foregroundStyle(EnRutaStyle.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct SimulationQuickControlsPanel: View {
    @Environment(TrenLinkStore.self) private var store

    var body: some View {
        let canModify = store.enRuta.progress.nextStop != nil

        AVEPanel {
            Text("Controles rápidos del trayecto")
                .font(EnRutaStyle.font(15, bold: true))
                .foregroundStyle(EnRutaStyle.ink)

            HStack(spacing: 8) {
                SmallActionPill(title: "Próxima parada", filled: false, disabled: !canModify || store.enRuta.accelerated) {
                    store.enRuta.advanceToNextStop()
                }

                SmallActionPill(
                    title: store.enRuta.delay == 0 ? "Retraso +8 min" : "Quitar retraso",
                    filled: false,
                    disabled: !canModify
                ) {
                    store.enRuta.toggleDelay()
                }
            }

            SmallActionPill(title: "Limpiar avisos y reiniciar", filled: false) {
                store.clearSimulatedHistoryAndReset()
            }
        }
    }
}

private struct SmallActionPill: View {
    let title: String
    let filled: Bool
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(EnRutaStyle.font(13, bold: true))
                .foregroundStyle(filled ? .white : (disabled ? EnRutaStyle.muted : EnRutaStyle.purple))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(maxWidth: filled ? nil : .infinity)
                .background(
                    filled ? EnRutaStyle.purple : Color.clear,
                    in: Capsule()
                )
                .overlay(
                    Capsule().strokeBorder(filled ? Color.clear : EnRutaStyle.stopGrey, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}
