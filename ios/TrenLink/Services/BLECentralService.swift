import Foundation
import CoreBluetooth
import Observation
import TrenLinkCore

public enum BLECentralStatus: Equatable, Sendable {
    case authorizeNearby
    case enableNearby
}

/// CoreBluetooth receiver strictly aligned with Pablo's Pico 2 W BLE v2 broadcast
/// (`0xFFFF` Manufacturer Data + `TL\x02\x04` + CRC32 + `TL6` zlib / UTF-8).
@Observable
@MainActor
public final class BLECentralService {
    public var adapterState: CBManagerState = .unknown
    public var isScanning: Bool = false
    /// Mirrors `Announcements.status` in `android/enruta/` (`nil` while receiving/ready).
    public var status: BLECentralStatus? = nil

    public var onPicoPAReceived: ((PicoDecodedNotice) -> Void)?

    private var centralManager: CBCentralManager!
    private var delegateProxy: CentralDelegateProxy!
    private var picoAssembler = PicoV2FragmentsAssembler()
    private var lastPicoMessageId: UInt32?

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

    public func startScanning() {
        switch adapterState {
        case .poweredOn:
            isScanning = true
            status = nil
            centralManager.scanForPeripherals(
                withServices: nil,
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
            )
        case .unauthorized:
            isScanning = false
            status = .authorizeNearby
        case .poweredOff, .unsupported:
            isScanning = false
            status = .enableNearby
        default:
            isScanning = false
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
            isScanning = false
            status = .authorizeNearby
        case .poweredOff, .unsupported:
            isScanning = false
            status = .enableNearby
        default:
            break
        }
    }

    fileprivate func handleDiscovery(advertisementData: [String: Any]) {
        guard isScanning,
              let mfgData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data,
              picoAssembler.isPicoV2Frame(manufacturerData: mfgData),
              let notice = picoAssembler.accept(manufacturerData: mfgData),
              notice.id != lastPicoMessageId else {
            return
        }
        lastPicoMessageId = notice.id
        status = nil
        onPicoPAReceived?(notice)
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
