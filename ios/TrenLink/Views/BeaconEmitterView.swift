import SwiftUI
import TrenLinkCore

struct BeaconEmitterView: View {
    @Environment(TrenLinkStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var customPAText: String = "Attention passengers: next C-4a train will depart from Platform 6."

    var body: some View {
        let emitter = store.blePeripheral

        NavigationStack {
            List {
                Section {
                    HStack {
                        Text("Broadcaster Status")
                        Spacer()
                        Text(emitter.isAdvertising ? "Broadcasting (\(emitter.activeLocalName))" : "Stopped")
                            .font(.caption.bold())
                            .foregroundStyle(emitter.isAdvertising ? RenfeTheme.confirmGreen : .secondary)
                    }
                    HStack {
                        Text("Subscribed Centrals")
                        Spacer()
                        Text("\(emitter.subscribedCentralsCount)")
                            .monospacedDigit()
                    }
                    Text(emitter.emitterLog)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if emitter.isAdvertising {
                        Button("Stop BLE Broadcast", role: .destructive) {
                            emitter.stopBeacon()
                        }
                    } else {
                        Button("Start TrenLink Beacon Broadcast") {
                            emitter.startBeacon(localName: "TL-ATO-V4")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(RenfeTheme.renfePurple)
                    }
                } header: {
                    Text("TrenLink GATT Peripheral")
                }

                Section("Broadcast platform & onboard scenarios") {
                    Button("1. Atocha Platform Confirmed (C-4a Track 4)") {
                        emitter.broadcastPlatform(DemoScenarios.atochaConfirmed(), localName: "TL-ATO-V4")
                    }
                    Button("2. Atocha Platform Track Change (4 → 6)") {
                        emitter.broadcastPlatform(DemoScenarios.atochaTrackChange(), localName: "TL-ATO-CHG")
                    }
                    Button("3. Onboard C-4a Sol Tunnel + TSR 45 km/h") {
                        emitter.broadcastTelemetry(DemoScenarios.solTunnelLTV(), localName: "TL-C4a-SOL")
                    }
                    Button("4. Onboard AVE S-103 + TSR 160 km/h") {
                        emitter.broadcastTelemetry(DemoScenarios.aveS103Telemetry(), localName: "TL-AVE-103")
                    }
                }

                Section("Broadcast Live PA over BLE") {
                    Button("PA: Atocha platform change (7 languages)") {
                        emitter.broadcastPA(DemoScenarios.trackChangePA())
                    }
                    Button("PA: Adif Temporary Speed Restriction") {
                        emitter.broadcastPA(DemoScenarios.ltvTunnelPA())
                    }
                    TextField("Custom announcement", text: $customPAText, axis: .vertical)
                    Button("Broadcast custom announcement") {
                        let pa = PAAnnouncement(
                            id: "PA-IPHONE-\(Int(Date().timeIntervalSince1970))",
                            source: "iPhone Beacon Broadcaster",
                            stationOrTrainLabel: "Direct PA · BLE",
                            urgency: .warning,
                            textEs: customPAText,
                            translations: [
                                "en": customPAText,
                                "fr": "[BLE Live] \(customPAText)",
                                "de": "[BLE Live] \(customPAText)",
                                "ar": "[BLE Live] \(customPAText)",
                                "zh": "[BLE Live] \(customPAText)",
                                "uk": "[BLE Live] \(customPAText)"
                            ],
                            confidence: 0.99
                        )
                        emitter.broadcastPA(pa)
                    }
                }
            }
            .navigationTitle("BLE Beacon Broadcaster")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
