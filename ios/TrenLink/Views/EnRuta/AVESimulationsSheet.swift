import SwiftUI
import UIKit
import TrenLinkCore

/// Dedicated Simulation Center designed for Live Activity, Dynamic Island, live Train Status (`TL0205`),
/// and Lock Screen notification demos (allows testing and App Store review without physical Pico 2 W hardware).
struct AVESimulationsSheet: View {
    @Environment(TrenLinkStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let s = store.strings

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SimulationStatusPanel()
                    SimulationLockScreenPanel()
                    SimulationTrainStatusPanel()
                    SimulationAutoDemoPanel()

                    VStack(alignment: .leading, spacing: 10) {
                        Text(s.scenariosSectionTitle)
                            .font(EnRutaStyle.font(17, bold: true))
                            .foregroundStyle(EnRutaStyle.ink)
                            .padding(.top, 4)

                        ForEach(AVESimulationCatalog.scenarios) { scenario in
                            SimulationScenarioCard(scenario: scenario)
                        }
                    }

                    SimulationQuickControlsPanel()

                    if let feedback = store.lastSimulationFeedbackText {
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
            .navigationTitle(s.simulationsNavTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(s.closeButton) {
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
        let s = store.strings

        AVEPanel {
            Text(s.statusPanelTitle)
                .font(EnRutaStyle.font(16, bold: true))
                .foregroundStyle(EnRutaStyle.ink)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.liveActivityRowTitle)
                        .font(EnRutaStyle.font(13, medium: true))
                        .foregroundStyle(EnRutaStyle.muted)
                    Text(store.liveActivity.statusText(for: store.selectedLanguage))
                        .font(EnRutaStyle.font(14, bold: true))
                        .foregroundStyle(liveStatusColor)
                }
                Spacer()
                if store.liveActivity.state == .disabledBySystem {
                    SmallActionPill(title: s.actionSettings, filled: false) {
                        openAppSettings()
                    }
                } else {
                    SmallActionPill(
                        title: store.enRuta.liveEnabled ? s.actionStop : s.actionStart,
                        filled: !store.enRuta.liveEnabled
                    ) {
                        store.enRuta.toggleLiveActivity()
                    }
                }
            }

            Divider().background(EnRutaStyle.line)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.notificationsRowTitle)
                        .font(EnRutaStyle.font(13, medium: true))
                        .foregroundStyle(EnRutaStyle.muted)
                    Text(store.notifications.statusLabel(for: store.selectedLanguage))
                        .font(EnRutaStyle.font(14, bold: true))
                        .foregroundStyle(store.notifications.isAuthorized ? EnRutaStyle.onTimeText : EnRutaStyle.delayText)
                }
                Spacer()
                if store.notifications.authorizationStatus == .notDetermined {
                    SmallActionPill(title: s.actionAllow, filled: true) {
                        Task {
                            _ = await store.notifications.requestPermission()
                        }
                    }
                } else if !store.notifications.isAuthorized {
                    SmallActionPill(title: s.actionSettings, filled: false) {
                        openAppSettings()
                    }
                }
            }

            Divider().background(EnRutaStyle.line)

            HStack {
                Text(s.languageRowTitle)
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
        case .inactive, .stopped:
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
        let s = store.strings

        AVEPanel {
            Toggle(isOn: $bindableStore.lockScreenDelayEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.lockScreenDelayTitle)
                        .font(EnRutaStyle.font(15, bold: true))
                        .foregroundStyle(EnRutaStyle.ink)
                    Text(s.lockScreenDelayHelp)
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
                        Text(s.sendingCountdownBanner(seconds: store.pendingCountdownSeconds))
                            .font(EnRutaStyle.font(13, bold: true))
                            .foregroundStyle(EnRutaStyle.purple)
                        if let title = store.pendingCountdownTitle {
                            Text(title)
                                .font(EnRutaStyle.font(12))
                                .foregroundStyle(EnRutaStyle.ink)
                        }
                    }
                    Spacer()
                    Button(s.actionCancel) {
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

private struct SimulationTrainStatusPanel: View {
    @Environment(TrenLinkStore.self) private var store

    var body: some View {
        let s = store.strings
        let lang = store.selectedLanguage

        AVEPanel {
            Text(s.liveTelemetrySectionTitle)
                .font(EnRutaStyle.font(16, bold: true))
                .foregroundStyle(EnRutaStyle.ink)

            Text(s.liveTelemetrySectionHelp)
                .font(EnRutaStyle.font(13))
                .foregroundStyle(EnRutaStyle.muted)
                .fixedSize(horizontal: false, vertical: true)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(AVESimulationCatalog.trainStatusPresets) { preset in
                    Button {
                        store.runTrainStatusSimulation(preset)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                Image(systemName: preset.symbolName)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(preset.isAlert ? EnRutaStyle.delayText : EnRutaStyle.purple)
                                Spacer()
                            }
                            Text(preset.title(for: lang))
                                .font(EnRutaStyle.font(13, bold: true))
                                .foregroundStyle(EnRutaStyle.ink)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                            Text(preset.subtitle(for: lang))
                                .font(EnRutaStyle.font(11))
                                .foregroundStyle(EnRutaStyle.muted)
                                .multilineTextAlignment(.leading)
                                .lineLimit(1)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            preset.isAlert ? EnRutaStyle.delayBg.opacity(0.65) : EnRutaStyle.lilac.opacity(0.65),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct SimulationAutoDemoPanel: View {
    @Environment(TrenLinkStore.self) private var store

    var body: some View {
        let s = store.strings

        AVEPanel {
            HStack {
                Text(s.guidedStoryTitle)
                    .font(EnRutaStyle.font(16, bold: true))
                    .foregroundStyle(EnRutaStyle.ink)
                Spacer()
                Text(s.guidedStoryBadge(count: AVESimulationCatalog.guidedStory.count))
                    .font(EnRutaStyle.font(12, bold: true))
                    .foregroundStyle(EnRutaStyle.purple)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(EnRutaStyle.lilac, in: Capsule())
            }

            Text(s.guidedStoryDescription)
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
                Text(store.isAutoDemoRunning ? s.stopGuidedStory : s.startGuidedStory)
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
        let s = store.strings
        let lang = store.selectedLanguage
        let isAlertStyle = scenario.delay > 0 || scenario.isUrgent

        Button {
            store.runSimulation(scenario)
        } label: {
            AVEPanel {
                HStack(spacing: 8) {
                    Image(systemName: scenario.symbolName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isAlertStyle ? EnRutaStyle.delayText : EnRutaStyle.purple)

                    Text(scenario.category.title(for: lang))
                        .font(EnRutaStyle.font(12, bold: true))
                        .foregroundStyle(isAlertStyle ? EnRutaStyle.delayText : EnRutaStyle.purple)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            isAlertStyle ? EnRutaStyle.delayBg : EnRutaStyle.lilac,
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                        )

                    Spacer()

                    Text(store.lockScreenDelayEnabled ? s.simulateIn5sButton : s.simulateButton)
                        .font(EnRutaStyle.font(12, bold: true))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(EnRutaStyle.purple, in: Capsule())
                }

                Text(scenario.title(for: lang))
                    .font(EnRutaStyle.font(16, bold: true))
                    .foregroundStyle(EnRutaStyle.ink)

                Text(scenario.subtitle(for: lang))
                    .font(EnRutaStyle.font(13, medium: true))
                    .foregroundStyle(EnRutaStyle.muted)

                Text(scenario.text(for: lang))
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
        let s = store.strings
        let canModify = store.enRuta.progress.nextStop != nil

        AVEPanel {
            Text(s.quickControlsTitle)
                .font(EnRutaStyle.font(15, bold: true))
                .foregroundStyle(EnRutaStyle.ink)

            SmallActionPill(
                title: store.enRuta.accelerated
                    ? s.pauseSimulation
                    : (canModify ? s.startSimulation : s.repeatSimulation),
                filled: store.enRuta.accelerated,
                fullWidth: true
            ) {
                store.enRuta.toggleAcceleratedSimulation()
            }

            HStack(spacing: 8) {
                SmallActionPill(title: s.quickNextStop, filled: false, disabled: !canModify || store.enRuta.accelerated) {
                    store.enRuta.advanceToNextStop()
                }

                SmallActionPill(
                    title: store.enRuta.delay == 0 ? s.quickAddDelay : s.quickRemoveDelay,
                    filled: false,
                    disabled: !canModify
                ) {
                    store.enRuta.toggleDelay()
                }
            }

            SmallActionPill(title: s.clearAndResetButton, filled: false) {
                store.clearSimulatedHistoryAndReset()
            }
        }
    }
}

private struct SmallActionPill: View {
    let title: String
    let filled: Bool
    var disabled: Bool = false
    var fullWidth: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(EnRutaStyle.font(13, bold: true))
                .foregroundStyle(filled ? .white : (disabled ? EnRutaStyle.muted : EnRutaStyle.purple))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(maxWidth: (fullWidth || !filled) ? .infinity : nil)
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
