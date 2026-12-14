import Foundation

#if os(macOS)
import CoreBluetooth
import TrenLinkCore

final class BeaconSimulatorController: NSObject, CBPeripheralManagerDelegate {
    private let serviceUUID = CBUUID(string: TrenLinkBLE.serviceUUID)
    private let platformCharUUID = CBUUID(string: TrenLinkBLE.platformCharacteristicUUID)
    private let telemetryCharUUID = CBUUID(string: TrenLinkBLE.telemetryCharacteristicUUID)
    private let paCharUUID = CBUUID(string: TrenLinkBLE.paCharacteristicUUID)

    private var peripheralManager: CBPeripheralManager!
    private var platformChar: CBMutableCharacteristic!
    private var telemetryChar: CBMutableCharacteristic!
    private var paChar: CBMutableCharacteristic!

    private var currentPlatformData = Data()
    private var currentTelemetryData = Data()
    private var currentPAData = Data()
    private var currentLocalName = "TL-ATO-V4"
    private var isAdvertising = false
    private var serviceAdded = false

    private var pendingNotifications: [(data: Data, characteristic: CBMutableCharacteristic)] = []
    private var speedPulseTimer: DispatchSourceTimer?
    private var speedPulseTick = 0

    override init() {
        super.init()
        let queue = DispatchQueue(label: "com.trenlink.beaconsim.ble")
        self.peripheralManager = CBPeripheralManager(delegate: self, queue: queue)
    }

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        switch peripheral.state {
        case .poweredOn:
            print("[BLE] Bluetooth adapter powered on. Registering TrenLink GATT service...")
            setupServiceIfNeeded()
        case .unauthorized:
            print("[BLE] ERROR: Bluetooth permission denied on macOS. Check System Settings > Privacy & Security > Bluetooth.")
        case .poweredOff:
            print("[BLE] Bluetooth is powered off on this Mac.")
        case .unsupported:
            print("[BLE] BLE peripheral mode is not supported on this hardware.")
        default:
            print("[BLE] Bluetooth state: \(peripheral.state.rawValue)")
        }
    }

    private func setupServiceIfNeeded() {
        guard !serviceAdded else { return }
        serviceAdded = true

        platformChar = CBMutableCharacteristic(
            type: platformCharUUID,
            properties: [.read, .notify],
            value: nil,
            permissions: [.readable]
        )
        telemetryChar = CBMutableCharacteristic(
            type: telemetryCharUUID,
            properties: [.read, .notify],
            value: nil,
            permissions: [.readable]
        )
        paChar = CBMutableCharacteristic(
            type: paCharUUID,
            properties: [.read, .notify],
            value: nil,
            permissions: [.readable]
        )

        let service = CBMutableService(type: serviceUUID, primary: true)
        service.characteristics = [platformChar, telemetryChar, paChar]

        let encoder = JSONEncoder()
        if let pData = try? encoder.encode(DemoScenarios.atochaConfirmed()) {
            currentPlatformData = pData
        }
        if let tData = try? encoder.encode(DemoScenarios.solTunnelLTV()) {
            currentTelemetryData = tData
        }
        if let paData = try? encoder.encode(DemoScenarios.nextStopSolPA()) {
            currentPAData = paData
        }

        peripheralManager.add(service)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error {
            print("[BLE] Error registering service: \(error.localizedDescription)")
            return
        }
        print("[BLE] TrenLink service ready (\(TrenLinkBLE.serviceUUID)).")
        startAdvertising(localName: currentLocalName)
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        if let error {
            print("[BLE] Error starting advertising: \(error.localizedDescription)")
            isAdvertising = false
            return
        }
        isAdvertising = true
        print("[BLE] Broadcasting beacon as '\(currentLocalName)'. Waiting for TrenLink iOS app...")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        let sourceData: Data
        switch request.characteristic.uuid {
        case platformCharUUID:
            sourceData = currentPlatformData
        case telemetryCharUUID:
            sourceData = currentTelemetryData
        case paCharUUID:
            sourceData = currentPAData
        default:
            peripheral.respond(to: request, withResult: .attributeNotFound)
            return
        }

        if request.offset > sourceData.count {
            peripheral.respond(to: request, withResult: .invalidOffset)
            return
        }
        request.value = sourceData.subdata(in: request.offset..<sourceData.count)
        peripheral.respond(to: request, withResult: .success)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        print("[BLE] iPhone subscribed to characteristic \(characteristic.uuid.uuidString.prefix(8))...")
        switch characteristic.uuid {
        case platformCharUUID where !currentPlatformData.isEmpty:
            enqueueNotify(payload: currentPlatformData, on: platformChar)
        case telemetryCharUUID where !currentTelemetryData.isEmpty:
            enqueueNotify(payload: currentTelemetryData, on: telemetryChar)
        case paCharUUID where !currentPAData.isEmpty:
            enqueueNotify(payload: currentPAData, on: paChar)
        default:
            break
        }
    }

    func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
        flushPendingNotifications()
    }

    private func startAdvertising(localName: String) {
        currentLocalName = localName
        if peripheralManager.isAdvertising {
            peripheralManager.stopAdvertising()
        }
        peripheralManager.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [serviceUUID],
            CBAdvertisementDataLocalNameKey: localName
        ])
    }

    private func enqueueNotify(payload: Data, on characteristic: CBMutableCharacteristic) {
        let chunks = BLEChunkCodec.split(payload: payload, maxChunkPayload: 150)
        for chunk in chunks {
            pendingNotifications.append((chunk, characteristic))
        }
        flushPendingNotifications()
    }

    private func flushPendingNotifications() {
        while !pendingNotifications.isEmpty {
            let next = pendingNotifications[0]
            let sent = peripheralManager.updateValue(next.data, for: next.characteristic, onSubscribedCentrals: nil)
            if sent {
                pendingNotifications.removeFirst()
            } else {
                break
            }
        }
    }

    func emitPlatform(_ payload: PlatformBeaconPayload, localName: String) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        currentPlatformData = data
        startAdvertising(localName: localName)
        enqueueNotify(payload: data, on: platformChar)
        print("[Broadcast] Platform \(payload.stationName) Track \(payload.platform) -> \(payload.incomingLineCode) \(payload.incomingDestination)")
    }

    func emitTelemetry(_ payload: OnboardTelemetryPayload, localName: String) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        currentTelemetryData = data
        startAdvertising(localName: localName)
        enqueueNotify(payload: data, on: telemetryChar)
        print("[Broadcast] Onboard \(payload.lineCode) #\(payload.trainNumber) · \(payload.speedKmh) km/h · TSR: \(payload.ltv.isActive ? "\(payload.ltv.limitKmh) km/h" : "None")")
    }

    func emitPA(_ payload: PAAnnouncement) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        currentPAData = data
        enqueueNotify(payload: data, on: paChar)
        print("[Broadcast] Live PA [\(payload.urgency.label)]: \(payload.text(for: .en))")
    }

    func toggleSpeedPulse() {
        if let timer = speedPulseTimer {
            timer.cancel()
            speedPulseTimer = nil
            print("[Pulse] Dynamic speed simulation stopped.")
            return
        }

        print("[Pulse] Starting speed pulse every 2s (C-4a Sol Tunnel). Press [9] again to stop.")
        let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .userInitiated))
        timer.schedule(deadline: .now(), repeating: 2.0)
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            self.speedPulseTick += 1
            var telemetry = DemoScenarios.solTunnelLTV()
            let speeds = [38, 42, 44, 41, 35, 45, 43]
            telemetry.speedKmh = speeds[self.speedPulseTick % speeds.count]
            self.emitTelemetry(telemetry, localName: "TL-C4a-SOL")
        }
        speedPulseTimer = timer
        timer.resume()
    }
}

func printMenu() {
    print("""

    ============================================================
       TrenLink BLE Beacon Simulator (macOS Peripheral)
    ============================================================
      [1] Platform Atocha: Confirmed train (C-4a Platform 4)
      [2] Platform Atocha: Track change (C-3 on Track 4 -> C-4a Track 6)
      [3] Onboard Cercanías C-4a: Sol Tunnel + Adif TSR 45 km/h
      [4] Onboard AVE S-103: Full telemetry + Café + TSR 160 km/h
      [5] Live PA: Atocha platform change (Urgent · 7 languages)
      [6] Live PA: Adif TSR slowdown (Advisory · 7 languages)
      [7] Live PA: Next stop Nuevos Ministerios (Notice · 7 languages)
      [8] Custom Live PA announcement (type text in console)
      [9] Toggle dynamic speed pulse (2s interval)
      [q] Quit
    ------------------------------------------------------------
    Select an option and press Enter:
    """, terminator: " ")
}

@main
struct TrenLinkBeaconSimCLI {
    static func main() {
        let controller = BeaconSimulatorController()

        DispatchQueue.global(qos: .userInitiated).async {
            Thread.sleep(forTimeInterval: 0.7)
            while true {
                printMenu()
                guard let line = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
                    continue
                }
                switch line {
                case "1":
                    controller.emitPlatform(DemoScenarios.atochaConfirmed(), localName: "TL-ATO-V4")
                case "2":
                    controller.emitPlatform(DemoScenarios.atochaTrackChange(), localName: "TL-ATO-CHG")
                case "3":
                    controller.emitTelemetry(DemoScenarios.solTunnelLTV(), localName: "TL-C4a-SOL")
                case "4":
                    controller.emitTelemetry(DemoScenarios.aveS103Telemetry(), localName: "TL-AVE-103")
                case "5":
                    controller.emitPA(DemoScenarios.trackChangePA())
                case "6":
                    controller.emitPA(DemoScenarios.ltvTunnelPA())
                case "7":
                    controller.emitPA(DemoScenarios.nextStopSolPA())
                case "8":
                    print("Enter PA announcement text: ", terminator: "")
                    if let customText = readLine(), !customText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        let pa = PAAnnouncement(
                            id: "PA-CUSTOM-\(Int(Date().timeIntervalSince1970))",
                            source: "Platform / Mac Beacon",
                            stationOrTrainLabel: "Direct PA · BLE",
                            urgency: .warning,
                            textEs: customText,
                            translations: [
                                "en": customText,
                                "fr": "[BLE Live] \(customText)",
                                "de": "[BLE Live] \(customText)",
                                "ar": "[BLE Live] \(customText)",
                                "zh": "[BLE Live] \(customText)",
                                "uk": "[BLE Live] \(customText)"
                            ],
                            confidence: 0.99
                        )
                        controller.emitPA(pa)
                    }
                case "9":
                    controller.toggleSpeedPulse()
                case "q", "quit", "exit":
                    print("Shutting down TrenLinkBeaconSim...")
                    exit(0)
                default:
                    print("Unrecognized option.")
                }
            }
        }

        RunLoop.main.run()
    }
}

#else
@main
struct StubMain {
    static func main() {}
}
#endif
