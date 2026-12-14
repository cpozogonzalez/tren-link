import Foundation
import CoreBluetooth
import Observation
import UIKit
import TrenLinkCore

public struct DiscoveredBeacon: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var rssi: Int
    public var isTrenLinkService: Bool
    public var compactInfo: CompactBeaconAdvertisement?
    public var isConnected: Bool
    public var lastSeen: Date

    public var estimatedDistanceMeters: Double {
        let txPower = -59.0
        let ratio = (txPower - Double(rssi)) / 22.0
        return max(0.3, min(60.0, pow(10.0, ratio)))
    }
}

public struct BLEFrameLogEntry: Identifiable, Sendable {
    public let id = UUID()
    public let timestamp: Date
    public let kind: String
    public let summary: String
}

@Observable
@MainActor
public final class BLECentralService {
    public var adapterState: CBManagerState = .unknown
    public var isScanning: Bool = false
    public var showAllBLEDevices: Bool = false {
        didSet {
            if isScanning {
                restartScan()
            }
        }
    }
    public var discoveredBeacons: [DiscoveredBeacon] = []
    public var connectedBeaconName: String?
    public var frameLogs: [BLEFrameLogEntry] = []

    // Pablo's Pico 2 W BLE v2 Manufacturer Data stream (0xFFFF + "TL\x02\x04")
    public var picoStatusText: String = "Preparando TrenLink"
    public var picoPacketsReceived: Int = 0
    public var lastPicoMessageId: UInt32?

    public var onPlatformReceived: ((PlatformBeaconPayload) -> Void)?
    public var onTelemetryReceived: ((OnboardTelemetryPayload) -> Void)?
    public var onPAReceived: ((PAAnnouncement) -> Void)?
    public var onPicoPAReceived: ((PicoDecodedNotice) -> Void)?
    public var onControlEventReceived: ((RemoteControlEvent) -> Void)?

    private let serviceUUID = CBUUID(string: TrenLinkBLE.serviceUUID)
    private let platformCharUUID = CBUUID(string: TrenLinkBLE.platformCharacteristicUUID)
    private let telemetryCharUUID = CBUUID(string: TrenLinkBLE.telemetryCharacteristicUUID)
    private let paCharUUID = CBUUID(string: TrenLinkBLE.paCharacteristicUUID)
    private let controlCharUUID = CBUUID(string: TrenLinkBLE.controlCharacteristicUUID)

    private var centralManager: CBCentralManager!
    private var delegateProxy: CentralDelegateProxy!
    private var peripheralsById: [UUID: CBPeripheral] = [:]
    private var connectedPeripheral: CBPeripheral?
    private var assembler = BLEChunkAssembler()
    private var picoAssembler = PicoV2FragmentsAssembler()
    private var seenPicoFragmentKeys: Set<UInt64> = []

    public var adapterStateDescription: String {
        switch adapterState {
        case .poweredOn: return "Bluetooth Ready"
        case .poweredOff: return "Bluetooth Off"
        case .unauthorized: return "Bluetooth Unauthorized"
        case .unsupported: return "BLE Unsupported"
        case .resetting: return "Resetting Bluetooth"
        default: return "Initializing..."
        }
    }

    public init() {
        let proxy = CentralDelegateProxy()
        proxy.owner = self
        self.delegateProxy = proxy
        let queue = DispatchQueue(label: "com.trenlink.ble.central")
        self.centralManager = CBCentralManager(delegate: proxy, queue: queue)
    }

    public func startScanning() {
        guard adapterState == .poweredOn else {
            picoStatusText = adapterState == .unauthorized
                ? "Autoriza Bluetooth en Ajustes"
                : (adapterState == .poweredOff ? "Activa el Bluetooth del iPhone" : "Preparando TrenLink")
            appendLog(kind: "System", summary: "Waiting for Bluetooth power on (\(adapterStateDescription))")
            return
        }
        isScanning = true
        picoStatusText = "Escuchando · TrenLink"
        // Scan with services: nil so CoreBluetooth delivers non-connectable Manufacturer Data beacons
        // (such as Pablo's Pico 2 W) alongside Mac Web Control Center GATT peripherals.
        centralManager.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
        appendLog(kind: "Scanner", summary: "Scanning BLE beacons (Pico 2 W PA v2 + TrenLink GATT)")
    }

    public func stopScanning() {
        isScanning = false
        centralManager.stopScan()
        picoStatusText = "Desconectado"
        appendLog(kind: "Scanner", summary: "BLE scan stopped")
    }

    public func injectSimulatedPicoPA(translations: [String: String]) {
        let frames = PicoV2PAEncoder.encode(translations: translations, compress: true, includeCompanyID: true)
        guard !frames.isEmpty else { return }
        let simAssembler = PicoV2FragmentsAssembler()
        var decoded: PicoDecodedNotice?
        for frame in frames {
            if let notice = simAssembler.accept(manufacturerData: frame) {
                decoded = notice
            }
        }
        if let notice = decoded {
            lastPicoMessageId = notice.id
            picoPacketsReceived += 1
            picoStatusText = "Señal recibida · TrenLink"
            appendLog(kind: "Pico 2 W Sim", summary: "\(frames.count) frags · \(notice.text(for: .es))")
            onPicoPAReceived?(notice)
        }
    }

    private func restartScan() {
        centralManager.stopScan()
        startScanning()
    }

    public func connect(to beaconId: UUID) {
        guard let peripheral = peripheralsById[beaconId] else { return }
        if let current = connectedPeripheral, current.identifier != beaconId {
            centralManager.cancelPeripheralConnection(current)
        }
        connectedPeripheral = peripheral
        peripheral.delegate = delegateProxy
        centralManager.connect(peripheral, options: nil)
        appendLog(kind: "GATT", summary: "Connecting to \(peripheral.name ?? beaconId.uuidString.prefix(8).description)...")
    }

    public func disconnect() {
        guard let current = connectedPeripheral else { return }
        centralManager.cancelPeripheralConnection(current)
        connectedPeripheral = nil
        connectedBeaconName = nil
    }

    private func appendLog(kind: String, summary: String) {
        frameLogs.insert(BLEFrameLogEntry(timestamp: Date(), kind: kind, summary: summary), at: 0)
        if frameLogs.count > 40 {
            frameLogs.removeLast(frameLogs.count - 40)
        }
    }

    // MARK: - Delegate Callbacks on MainActor

    fileprivate func handleStateUpdate(_ state: CBManagerState) {
        adapterState = state
        if state == .poweredOn && !isScanning {
            startScanning()
        } else if state != .poweredOn {
            isScanning = false
            picoStatusText = state == .unauthorized
                ? "Autoriza Bluetooth en Ajustes"
                : (state == .poweredOff ? "Activa el Bluetooth del iPhone" : "Preparando TrenLink")
        }
    }

    fileprivate func handleDiscovery(peripheral: CBPeripheral, advertisementData: [String: Any], rssi: Int) {
        guard rssi < 0 && rssi > -110 else { return }
        peripheralsById[peripheral.identifier] = peripheral

        let advServices = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let mfgData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data
        let compact = mfgData.flatMap { CompactBeaconAdvertisement.decode($0) }
        let isPicoFrame = mfgData.map { picoAssembler.isPicoV2Frame(manufacturerData: $0) } ?? false
        let rawName = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name
        let localName = rawName ?? (isPicoFrame ? "Pico 2 W · TrenLink PA" : "BLE Device")

        let isTrenLink = advServices.contains(serviceUUID) || compact != nil || isPicoFrame || localName.hasPrefix("TL-")
        if !showAllBLEDevices && !isTrenLink {
            return
        }

        if let index = discoveredBeacons.firstIndex(where: { $0.id == peripheral.identifier }) {
            let smoothedRSSI = Int((Double(discoveredBeacons[index].rssi) * 0.6) + (Double(rssi) * 0.4))
            discoveredBeacons[index].rssi = smoothedRSSI
            discoveredBeacons[index].name = localName
            discoveredBeacons[index].isTrenLinkService = isTrenLink
            discoveredBeacons[index].compactInfo = compact ?? discoveredBeacons[index].compactInfo
            discoveredBeacons[index].lastSeen = Date()
        } else {
            discoveredBeacons.append(DiscoveredBeacon(
                id: peripheral.identifier,
                name: localName,
                rssi: rssi,
                isTrenLinkService: isTrenLink,
                compactInfo: compact,
                isConnected: connectedPeripheral?.identifier == peripheral.identifier,
                lastSeen: Date()
            ))
            if isTrenLink {
                appendLog(kind: "Beacon", summary: "Detected beacon '\(localName)' (\(rssi) dBm)")
            }
        }

        discoveredBeacons.sort {
            if $0.isTrenLinkService != $1.isTrenLinkService {
                return $0.isTrenLinkService && !$1.isTrenLinkService
            }
            return $0.rssi > $1.rssi
        }

        if let mfgData, isPicoFrame {
            if let meta = picoAssembler.frameMetadata(manufacturerData: mfgData) {
                let fragKey = (UInt64(meta.id) << 16) | UInt64(meta.index)
                if seenPicoFragmentKeys.insert(fragKey).inserted {
                    if seenPicoFragmentKeys.count > 64 {
                        seenPicoFragmentKeys.removeAll()
                    }
                    appendLog(kind: "Pico 2 W", summary: "Frame \(meta.index + 1)/\(meta.count) · ID 0x\(String(meta.id, radix: 16))")
                }
            }
            if let notice = picoAssembler.accept(manufacturerData: mfgData), notice.id != lastPicoMessageId {
                lastPicoMessageId = notice.id
                picoPacketsReceived += 1
                picoStatusText = "Señal recibida · TrenLink"
                appendLog(kind: "Pico 2 W PA", summary: notice.text(for: .es))
                onPicoPAReceived?(notice)
            }
        }

        if let compact {
            appendLog(
                kind: "Adv 16B",
                summary: "\(compact.lineDisplayCode) · #\(compact.trainNumber) · \(compact.speedKmh) km/h · Platform \(compact.platformNumber)"
            )
        }

        if isTrenLink && connectedPeripheral == nil && advServices.contains(serviceUUID) {
            connect(to: peripheral.identifier)
        }
    }

    fileprivate func handleConnected(_ peripheral: CBPeripheral) {
        connectedPeripheral = peripheral
        connectedBeaconName = peripheral.name ?? "TrenLink Beacon"
        if let idx = discoveredBeacons.firstIndex(where: { $0.id == peripheral.identifier }) {
            discoveredBeacons[idx].isConnected = true
        }
        appendLog(kind: "GATT", summary: "Connected to \(connectedBeaconName ?? "Beacon"). Discovering service...")
        peripheral.discoverServices([serviceUUID])
    }

    fileprivate func handleDisconnected(_ peripheral: CBPeripheral, error: Error?) {
        if let idx = discoveredBeacons.firstIndex(where: { $0.id == peripheral.identifier }) {
            discoveredBeacons[idx].isConnected = false
        }
        let wasActive = connectedPeripheral?.identifier == peripheral.identifier
        if wasActive {
            connectedPeripheral = nil
            connectedBeaconName = nil
        }
        assembler.reset()
        appendLog(kind: "GATT", summary: "Disconnected from \(peripheral.name ?? "Beacon")\(error.map { " (\($0.localizedDescription))" } ?? "")")
        if wasActive && isScanning && adapterState == .poweredOn {
            connect(to: peripheral.identifier)
        }
    }

    fileprivate func handleServicesDiscovered(_ peripheral: CBPeripheral) {
        guard let services = peripheral.services else { return }
        for service in services where service.uuid == serviceUUID {
            peripheral.discoverCharacteristics(
                [platformCharUUID, telemetryCharUUID, paCharUUID, controlCharUUID],
                for: service
            )
        }
    }

    fileprivate func handleCharacteristicsDiscovered(_ peripheral: CBPeripheral, service: CBService) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics {
            if characteristic.properties.contains(.read) {
                peripheral.readValue(for: characteristic)
            }
            if characteristic.properties.contains(.notify) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
        appendLog(kind: "GATT", summary: "Subscribed to \(characteristics.count) TrenLink characteristics")
    }

    fileprivate func handleCharacteristicValue(_ characteristic: CBCharacteristic, data: Data?) {
        guard let data, !data.isEmpty else { return }
        let key = characteristic.uuid.uuidString
        guard let payload = assembler.ingest(data, forKey: key) else {
            return
        }

        let bgTask = UIApplication.shared.beginBackgroundTask(withName: "TrenLinkBLEUpdate")
        defer {
            if bgTask != .invalid {
                UIApplication.shared.endBackgroundTask(bgTask)
            }
        }

        let decoder = JSONDecoder()
        switch characteristic.uuid {
        case platformCharUUID:
            if let decoded = try? decoder.decode(PlatformBeaconPayload.self, from: payload) {
                appendLog(kind: "Platform BLE", summary: "\(decoded.stationName) Track \(decoded.platform): \(decoded.incomingLineCode) → \(decoded.incomingDestination)")
                onPlatformReceived?(decoded)
            }
        case telemetryCharUUID:
            if let decoded = try? decoder.decode(OnboardTelemetryPayload.self, from: payload) {
                appendLog(kind: "Onboard BLE", summary: "\(decoded.lineCode) #\(decoded.trainNumber) · \(decoded.speedKmh) km/h · Next: \(decoded.nextStopName)")
                onTelemetryReceived?(decoded)
            }
        case paCharUUID:
            if let decoded = try? decoder.decode(PAAnnouncement.self, from: payload) {
                appendLog(kind: "PA BLE", summary: "[\(decoded.urgency.label)] \(decoded.text(for: .en))")
                onPAReceived?(decoded)
            }
        case controlCharUUID:
            if let decoded = try? decoder.decode(RemoteControlEvent.self, from: payload) {
                appendLog(kind: "Web Control BLE", summary: "[\(decoded.displayMode.uppercased())] \(decoded.headline)")
                onControlEventReceived?(decoded)
            }
        default:
            break
        }
    }
}

private final class CentralDelegateProxy: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    weak var owner: BLECentralService?

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        Task { @MainActor [weak owner] in
            owner?.handleStateUpdate(state)
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let rssiValue = RSSI.intValue
        Task { @MainActor [weak owner] in
            owner?.handleDiscovery(peripheral: peripheral, advertisementData: advertisementData, rssi: rssiValue)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor [weak owner] in
            owner?.handleConnected(peripheral)
        }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor [weak owner] in
            owner?.handleDisconnected(peripheral, error: error)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        Task { @MainActor [weak owner] in
            owner?.handleServicesDiscovered(peripheral)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        Task { @MainActor [weak owner] in
            owner?.handleCharacteristicsDiscovered(peripheral, service: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        let data = characteristic.value
        Task { @MainActor [weak owner] in
            owner?.handleCharacteristicValue(characteristic, data: data)
        }
    }
}
