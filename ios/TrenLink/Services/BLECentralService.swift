import Foundation
import CoreBluetooth
import Observation
import TrenLinkCore

public enum BLECentralStatus: Equatable, Sendable {
    case authorizeNearby
    case enableNearby
}

/// CoreBluetooth receiver aligned with Pablo's Pico 2 W BLE v2 broadcasts:
/// - Fragmented PA notices (`0xFFFF` + `TL\x02\x04` + CRC32 + `TL6` zlib / UTF-8)
/// - Live Train Status frames (`0xFFFF` + `TL\x02\x05` + CRC16-CCITT, 15 bytes)
/// Includes periodic 20-minute scan refresh for long-running resilience matching `TrenLinkService.kt`.
@Observable
@MainActor
public final class BLECentralService {
    public var adapterState: CBManagerState = .unknown
    public var isScanning: Bool = false
    /// Mirrors `Announcements.status` in `android/enruta/` (`nil` while receiving/ready).
    public var status: BLECentralStatus? = nil
    /// Mirrors `MainActivity.picoDetected` (`true` while `TL\x02` frames arrived in the last 10 s).
    public private(set) var signalDetected: Bool = false
    public private(set) var lastPacketDate: Date? = nil

    public var onPicoPAReceived: ((PicoDecodedNotice) -> Void)?
    public var onTrainStatusReceived: ((TrainStatus) -> Void)?

    private var centralManager: CBCentralManager!
    private var delegateProxy: CentralDelegateProxy!
    private var picoAssembler = PicoV2FragmentsAssembler()
    private var refreshTask: Task<Void, Never>?
    private var signalExpiryTask: Task<Void, Never>?

    public init() {
        let proxy = CentralDelegateProxy()
        proxy.owner = self
        self.delegateProxy = proxy
        let queue = DispatchQueue(label: "com.trenlink.ble.pico")
        self.centralManager = CBCentralManager(delegate: proxy, queue: queue)
    }

    public func statusText(for language: PALanguage) -> String? {
        guard let status else { return nil }
        switch status {
        case .authorizeNearby:
            return language.strings.bleAuthorizeNearby
        case .enableNearby:
            return language.strings.bleEnableNearby
        }
    }

    public func ensureScanning() {
        if !isScanning && adapterState == .poweredOn {
            startScanning()
        }
    }

    public func startScanning() {
        switch adapterState {
        case .poweredOn:
            beginLowLatencyScan()
            schedulePeriodicRefresh()
        case .unauthorized:
            stopScanAndRefresh()
            status = .authorizeNearby
        case .poweredOff, .unsupported:
            stopScanAndRefresh()
            status = .enableNearby
        default:
            isScanning = false
        }
    }

    private func beginLowLatencyScan() {
        isScanning = true
        status = nil
        centralManager.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
    }

    private func stopScanAndRefresh() {
        refreshTask?.cancel()
        refreshTask = nil
        signalExpiryTask?.cancel()
        signalExpiryTask = nil
        signalDetected = false
        isScanning = false
    }

    public func markPacketDetected() {
        let now = Date()
        lastPacketDate = now
        signalDetected = true
        status = nil

        signalExpiryTask?.cancel()
        signalExpiryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard let self, !Task.isCancelled else { return }
            if let last = self.lastPacketDate, Date().timeIntervalSince(last) >= 10 {
                self.signalDetected = false
            }
        }
    }

    private func schedulePeriodicRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20 * 60))
                guard let self, !Task.isCancelled, self.isScanning, self.adapterState == .poweredOn else {
                    break
                }
                self.centralManager.stopScan()
                self.beginLowLatencyScan()
            }
        }
    }

    fileprivate func handleStateUpdate(_ state: CBManagerState) {
        adapterState = state
        switch state {
        case .poweredOn:
            if !isScanning {
                startScanning()
            } else {
                status = nil
            }
        case .unauthorized:
            stopScanAndRefresh()
            status = .authorizeNearby
        case .poweredOff, .unsupported:
            stopScanAndRefresh()
            status = .enableNearby
        default:
            break
        }
    }

    fileprivate func handleDiscovery(advertisementData: [String: Any]) {
        guard isScanning,
              let mfgData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data else {
            return
        }

        if PicoV2PacketDetector.isTrenLinkV2(manufacturerData: mfgData) {
            markPacketDetected()
        }

        if let trainStatus = PicoV2TrainStatusCodec.decode(manufacturerData: mfgData) {
            status = nil
            onTrainStatusReceived?(trainStatus)
            return
        }

        if picoAssembler.isPicoV2Frame(manufacturerData: mfgData),
           let notice = picoAssembler.accept(manufacturerData: mfgData) {
            status = nil
            onPicoPAReceived?(notice)
        }
    }
}

private final class CentralDelegateProxy: NSObject, CBCentralManagerDelegate {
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
        guard advertisementData[CBAdvertisementDataManufacturerDataKey] != nil else { return }
        Task { @MainActor [weak owner] in
            owner?.handleDiscovery(advertisementData: advertisementData)
        }
    }
}
