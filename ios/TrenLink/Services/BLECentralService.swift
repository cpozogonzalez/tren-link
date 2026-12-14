import Foundation
import CoreBluetooth
import Observation
import TrenLinkCore

/// CoreBluetooth receiver strictly aligned with Pablo's Pico 2 W BLE v2 broadcast
/// (`0xFFFF` Manufacturer Data + `TL\x02\x04` + CRC32 + `TL6` zlib / UTF-8).
@Observable
@MainActor
public final class BLECentralService {
    public var adapterState: CBManagerState = .unknown
    public var isScanning: Bool = false
    /// Mirrors `Announcements.status` in `android/enruta/` (`nil` while receiving/ready).
    public var enRutaStatus: String? = nil
    /// Mirrors `LivePA.kt` status string in `android/cercanias/`.
    public var cercaniasStatus: String = "Preparando TrenLink"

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

    public func startScanning() {
        switch adapterState {
        case .poweredOn:
            isScanning = true
            enRutaStatus = nil
            cercaniasStatus = "Escuchando · TrenLink"
            centralManager.scanForPeripherals(
                withServices: nil,
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
            )
        case .unauthorized:
            isScanning = false
            enRutaStatus = "Autoriza los dispositivos cercanos"
            cercaniasStatus = "Autoriza los dispositivos cercanos para recibir avisos"
        case .poweredOff, .unsupported:
            isScanning = false
            enRutaStatus = "Activa los dispositivos cercanos"
            cercaniasStatus = "Activa la radio del móvil"
        default:
            isScanning = false
            cercaniasStatus = "Preparando TrenLink"
        }
    }

    public func stopScanning() {
        isScanning = false
        centralManager.stopScan()
        cercaniasStatus = "Desconectado"
    }

    fileprivate func handleStateUpdate(_ state: CBManagerState) {
        adapterState = state
        switch state {
        case .poweredOn:
            if !isScanning {
                startScanning()
            } else {
                enRutaStatus = nil
                cercaniasStatus = "Escuchando · TrenLink"
            }
        case .unauthorized:
            isScanning = false
            enRutaStatus = "Autoriza los dispositivos cercanos"
            cercaniasStatus = "Autoriza los dispositivos cercanos para recibir avisos"
        case .poweredOff, .unsupported:
            isScanning = false
            enRutaStatus = "Activa los dispositivos cercanos"
            cercaniasStatus = "Activa la radio del móvil"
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
        enRutaStatus = nil
        cercaniasStatus = "Señal recibida · TrenLink"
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
