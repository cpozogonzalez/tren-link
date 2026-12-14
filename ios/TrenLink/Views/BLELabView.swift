import SwiftUI
import TrenLinkCore

struct BLELabView: View {
    @Environment(TrenLinkStore.self) private var store
    @State private var showEmitterSheet: Bool = false

    var body: some View {
        @Bindable var bindableStore = store
        @Bindable var central = store.bleCentral

        NavigationStack {
            List {
                Section {
                    HStack {
                        Text("Hardware Always-On Display")
                        Spacer()
                        Text(store.hardwareSupportsAOD ? "Compatible (Pro)" : "Sin AOD (Notificar siempre)")
                            .font(.caption)
                            .foregroundStyle(store.hardwareSupportsAOD ? RenfeTheme.confirmGreen : .secondary)
                    }

                    Toggle("Modo Always-On Display en el iPhone", isOn: $bindableStore.alwaysOnDisplayEnabled)
                        .tint(EnRutaStyle.purple)

                    HStack {
                        Text("Live Activity (Dynamic Island)")
                        Spacer()
                        Button(store.liveActivity.state == .active ? "Detener" : "Activar") {
                            store.toggleLiveActivity()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(store.liveActivity.state == .active ? .gray : EnRutaStyle.purple)
                    }
                } header: {
                    Text("Live Activity & Always-On Display")
                } footer: {
                    Text("Cuando el iPhone tiene Always-On Display activo y la Live Activity visible, se suprimen notificaciones redundantes salvo emergencia.")
                }

                Section {
                    HStack {
                        Text("Protocolo Pico 2 W (BLE v2)")
                        Spacer()
                        Text("\(central.picoPacketsReceived) avisos")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text(central.picoStatusText)
                        .font(.caption)
                        .foregroundStyle(central.picoPacketsReceived > 0 ? RenfeTheme.confirmGreen : .secondary)

                    Button {
                        central.injectSimulatedPicoPA(translations: [
                            "es": "Próxima parada, Madrid-Atocha Cercanías. Cambio de vía para trenes de alta velocidad.",
                            "en": "Next stop, Madrid-Atocha Cercanías. Platform change for high-speed trains.",
                            "fr": "Prochain arrêt, Madrid-Atocha Cercanías. Changement de voie pour les trains à grande vitesse.",
                            "ca": "Pròxima parada, Madrid-Atocha Cercanías. Canvi de via per a trens d’alta velocitat.",
                            "eu": "Hurrengo geltokia, Madrid-Atocha Cercanías. Trenbide aldaketa abiadura handiko trenetarako.",
                            "gl": "Próxima parada, Madrid-Atocha Cercanías. Cambio de vía para trens de alta velocidade."
                        ])
                    } label: {
                        Label("Inyectar paquete Pico 2 W (0xFFFF + TL6)", systemImage: "cpu")
                    }

                    Toggle("Simular túnel / sin cobertura móvil", isOn: $bindableStore.isTunnelOfflineSimulated)
                        .tint(EnRutaStyle.purple)

                    Button {
                        store.runScenarioAtochaConfirmed()
                    } label: {
                        Label("Escenario Control Web: C-4a Vía 4 confirmada", systemImage: "checkmark.seal.fill")
                    }

                    Button {
                        store.runScenarioAtochaTrackChange()
                    } label: {
                        Label("Escenario Control Web: Cambio de vía (4 → 6)", systemImage: "exclamationmark.octagon.fill")
                            .foregroundStyle(RenfeTheme.dangerRed)
                    }
                } header: {
                    Text("Recepción Pico 2 W & Control Web Mac")
                } footer: {
                    Text("Compatible directamente con la baliza Raspberry Pi Pico 2 W de megafonía (Manufacturer Data 0xFFFF) y con TrenLinkBeaconSim en macOS.")
                }

                Section("Emisor de baliza (2º iPhone)") {
                    Button {
                        showEmitterSheet = true
                    } label: {
                        HStack {
                            Label("Convertir este iPhone en baliza BLE", systemImage: "antenna.radiowaves.left.and.right")
                            Spacer()
                            if store.blePeripheral.isAdvertising {
                                Text("EMITIENDO")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(RenfeTheme.confirmGreen.opacity(0.2), in: Capsule())
                                    .foregroundStyle(RenfeTheme.confirmGreen)
                            }
                        }
                    }
                }

                Section {
                    HStack {
                        Text("Adaptador Bluetooth")
                        Spacer()
                        Text(central.adapterStateDescription)
                            .foregroundStyle(central.adapterState == .poweredOn ? RenfeTheme.confirmGreen : .secondary)
                    }

                    Toggle("Mostrar todos los dispositivos BLE", isOn: $central.showAllBLEDevices)

                    HStack {
                        Button(central.isScanning ? "Detener escaneo" : "Escanear BLE") {
                            if central.isScanning {
                                central.stopScanning()
                            } else {
                                central.startScanning()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(central.isScanning ? .gray : EnRutaStyle.purple)

                        if central.connectedBeaconName != nil {
                            Spacer()
                            Button("Desconectar") {
                                central.disconnect()
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    if central.discoveredBeacons.isEmpty {
                        Text("Escaneando Pico 2 W (0xFFFF) y servicio \(TrenLinkBLE.serviceUUID.prefix(8))…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(central.discoveredBeacons) { beacon in
                            Button {
                                central.connect(to: beacon.id)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(beacon.name)
                                                .font(.subheadline.bold())
                                                .foregroundStyle(.primary)
                                            if beacon.isTrenLinkService {
                                                Text("TRENLINK")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(EnRutaStyle.purple.opacity(0.18), in: Capsule())
                                                    .foregroundStyle(EnRutaStyle.purple)
                                            }
                                            if beacon.isConnected {
                                                Text("CONECTADO")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(RenfeTheme.confirmGreen.opacity(0.2), in: Capsule())
                                                    .foregroundStyle(RenfeTheme.confirmGreen)
                                            }
                                        }
                                        if let compact = beacon.compactInfo {
                                            Text("16B Frame: \(compact.lineDisplayCode) · #\(compact.trainNumber) · \(compact.speedKmh) km/h · Vía \(compact.platformNumber)")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        } else {
                                            Text(String(format: "Distancia est.: ~%.1f m", beacon.estimatedDistanceMeters))
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Text("\(beacon.rssi) dBm")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Radar CoreBluetooth en vivo")
                }

                Section("Tramas BLE recibidas") {
                    if central.frameLogs.isEmpty {
                        Text("Sin tramas BLE recibidas todavía.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(central.frameLogs.prefix(20)) { entry in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(entry.kind)
                                        .font(.caption2.bold())
                                        .foregroundStyle(EnRutaStyle.purple)
                                    Spacer()
                                    Text(entry.timestamp, style: .time)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Text(entry.summary)
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
            .navigationTitle("BLE · Demo Lab")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showEmitterSheet) {
                BeaconEmitterView()
                    .environment(store)
            }
        }
    }
}
