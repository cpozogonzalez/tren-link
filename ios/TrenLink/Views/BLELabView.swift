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
                    Toggle("Simulate Tunnel / No Cellular Signal", isOn: $bindableStore.isTunnelOfflineSimulated)
                        .tint(RenfeTheme.renfePurple)

                    Button {
                        store.runScenarioAtochaConfirmed()
                    } label: {
                        Label("Atocha Platform: Confirmed train (C-4a Track 4)", systemImage: "checkmark.seal.fill")
                    }

                    Button {
                        store.runScenarioAtochaTrackChange()
                    } label: {
                        Label("Atocha Platform: Last-minute track change (4 → 6)", systemImage: "exclamationmark.octagon.fill")
                            .foregroundStyle(RenfeTheme.dangerRed)
                    }

                    Button {
                        store.runScenarioSolTunnelLTV()
                    } label: {
                        Label("Onboard C-4a: Sol Tunnel + Adif TSR 45 km/h", systemImage: "tram.tunnel.fill")
                    }

                    Button {
                        store.runScenarioAVES103()
                    } label: {
                        Label("Onboard AVE S-103: Café Bar + TSR 160 km/h", systemImage: "bolt.horizontal.fill")
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Simulated onboard speed")
                            Spacer()
                            Text("\(store.onboardTelemetry.speedKmh) km/h")
                                .bold()
                                .monospacedDigit()
                        }
                        Slider(
                            value: Binding(
                                get: { Double(store.onboardTelemetry.speedKmh) },
                                set: { store.updateOnboardSpeed(Int($0), ltvActive: store.onboardTelemetry.ltv.isActive) }
                            ),
                            in: 0...Double(store.onboardTelemetry.maxSpeedKmh),
                            step: 2
                        )
                    }
                } header: {
                    Text("1-Tap Demo Scenarios (M3)")
                } footer: {
                    Text("Test every flow on a single iPhone, or pair with a Mac (TrenLinkBeaconSim) / 2nd iPhone over real BLE in Airplane Mode.")
                }

                Section("Beacon Broadcaster Mode (2nd iPhone)") {
                    Button {
                        showEmitterSheet = true
                    } label: {
                        HStack {
                            Label("Turn this iPhone into a BLE Beacon", systemImage: "antenna.radiowaves.left.and.right")
                            Spacer()
                            if store.blePeripheral.isAdvertising {
                                Text("BROADCASTING")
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
                        Text("Bluetooth Adapter")
                        Spacer()
                        Text(central.adapterStateDescription)
                            .foregroundStyle(central.adapterState == .poweredOn ? RenfeTheme.confirmGreen : .secondary)
                    }

                    Toggle("Show all nearby BLE devices", isOn: $central.showAllBLEDevices)

                    HStack {
                        Button(central.isScanning ? "Stop Scan" : "Scan BLE Beacons") {
                            if central.isScanning {
                                central.stopScanning()
                            } else {
                                central.startScanning()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(central.isScanning ? .gray : RenfeTheme.renfePurple)

                        if central.connectedBeaconName != nil {
                            Spacer()
                            Button("Disconnect") {
                                central.disconnect()
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    if central.discoveredBeacons.isEmpty {
                        Text("Scanning for beacons with UUID \(TrenLinkBLE.serviceUUID.prefix(8))…")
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
                                                    .background(RenfeTheme.renfePurple.opacity(0.18), in: Capsule())
                                                    .foregroundStyle(RenfeTheme.renfePurple)
                                            }
                                            if beacon.isConnected {
                                                Text("CONNECTED")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(RenfeTheme.confirmGreen.opacity(0.2), in: Capsule())
                                                    .foregroundStyle(RenfeTheme.confirmGreen)
                                            }
                                        }
                                        if let compact = beacon.compactInfo {
                                            Text("16B Frame: \(compact.lineDisplayCode) · #\(compact.trainNumber) · \(compact.speedKmh) km/h · Platform \(compact.platformNumber)")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        } else {
                                            Text(String(format: "Est. distance: ~%.1f m", beacon.estimatedDistanceMeters))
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
                    Text("Live CoreBluetooth Radar")
                }

                Section("Received BLE Frames") {
                    if central.frameLogs.isEmpty {
                        Text("No BLE frames received yet.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(central.frameLogs.prefix(15)) { entry in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(entry.kind)
                                        .font(.caption2.bold())
                                        .foregroundStyle(RenfeTheme.renfePurple)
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
