import Foundation
import CoreBluetooth
import Observation
import TrenLinkCore

@Observable
@MainActor
public final class BLEPeripheralService {
    public var adapterState: CBManagerState = .unknown
    public var isAdvertising: Bool = false
    public var activeLocalName: String = "TL-ATO-V4"
    public var subscribedCentralsCount: Int = 0
    public var emitterLog: String = "Ready to broadcast as a BLE beacon (2nd iPhone mode)"

    private let serviceUUID = CBUUID(string: TrenLinkBLE.serviceUUID)
    private let platformCharUUID = CBUUID(string: TrenLinkBLE.platformCharacteristicUUID)
    private let telemetryCharUUID = CBUUID(string: TrenLinkBLE.telemetryCharacteristicUUID)
    private let paCharUUID = CBUUID(string: TrenLinkBLE.paCharacteristicUUID)

    private var peripheralManager: CBPeripheralManager!
    private var delegateProxy: PeripheralDelegateProxy!
    private var platformChar: CBMutableCharacteristic!
    private var telemetryChar: CBMutableCharacteristic!
    private var paChar: CBMutableCharacteristic!
    private var serviceAdded = false

    private var currentPlatformData = Data()
    private var currentTelemetryData = Data()
    private var currentPAData = Data()
    private var pendingChunks: [(data: Data, characteristic: CBMutableCharacteristic)] = []

    public init() {
        let proxy = PeripheralDelegateProxy()
        proxy.owner = self
        self.delegateProxy = proxy
        self.peripheralManager = CBPeripheralManager(delegate: proxy, queue: nil)
    }

    public func startBeacon(localName: String = "TL-ATO-V4") {
        activeLocalName = localName
        guard adapterState == .poweredOn else {
            emitterLog = "Turn on Bluetooth to start broadcasting"
            return
        }
        setupServiceIfNeeded()
        if serviceAdded {
            advertise(localName: localName)
        }
    }

    public func stopBeacon() {
        peripheralManager.stopAdvertising()
        isAdvertising = false
        emitterLog = "BLE broadcast stopped"
    }

    public func broadcastPlatform(_ payload: PlatformBeaconPayload, localName: String) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        currentPlatformData = data
        startBeacon(localName: localName)
        if let platformChar {
            enqueue(payload: data, on: platformChar)
        }
        emitterLog = "Broadcasting platform: \(payload.incomingLineCode) Track \(payload.platform)"
    }

    public func broadcastTelemetry(_ payload: OnboardTelemetryPayload, localName: String) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        currentTelemetryData = data
        startBeacon(localName: localName)
        if let telemetryChar {
            enqueue(payload: data, on: telemetryChar)
        }
        emitterLog = "Broadcasting onboard: \(payload.lineCode) · \(payload.speedKmh) km/h"
    }

    public func broadcastPA(_ payload: PAAnnouncement) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        currentPAData = data
        if !isAdvertising {
            startBeacon(localName: activeLocalName)
        }
        if let paChar {
            enqueue(payload: data, on: paChar)
        }
        emitterLog = "PA broadcast sent: \(payload.urgency.label)"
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
        currentPlatformData = (try? encoder.encode(DemoScenarios.atochaConfirmed())) ?? Data()
        currentTelemetryData = (try? encoder.encode(DemoScenarios.solTunnelLTV())) ?? Data()
        currentPAData = (try? encoder.encode(DemoScenarios.nextStopSolPA())) ?? Data()

        peripheralManager.add(service)
    }

    private func advertise(localName: String) {
        if peripheralManager.isAdvertising {
            peripheralManager.stopAdvertising()
        }
        peripheralManager.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [serviceUUID],
            CBAdvertisementDataLocalNameKey: localName
        ])
    }

    private func enqueue(payload: Data, on characteristic: CBMutableCharacteristic) {
        let chunks = BLEChunkCodec.split(payload: payload, maxChunkPayload: 150)
        for chunk in chunks {
            pendingChunks.append((chunk, characteristic))
        }
        flushQueue()
    }

    private func flushQueue() {
        while !pendingChunks.isEmpty {
            let item = pendingChunks[0]
            let ok = peripheralManager.updateValue(item.data, for: item.characteristic, onSubscribedCentrals: nil)
            if ok {
                pendingChunks.removeFirst()
            } else {
                break
            }
        }
    }

    // MARK: - Delegate handlers

    fileprivate func handleState(_ state: CBManagerState) {
        adapterState = state
        if state != .poweredOn {
            isAdvertising = false
        }
    }

    fileprivate func handleServiceAdded(error: Error?) {
        if let error {
            emitterLog = "GATT service error: \(error.localizedDescription)"
            return
        }
        advertise(localName: activeLocalName)
    }

    fileprivate func handleAdvertisingStarted(error: Error?) {
        if let error {
            emitterLog = "Advertising error: \(error.localizedDescription)"
            isAdvertising = false
            return
        }
        isAdvertising = true
        emitterLog = "Broadcasting beacon '\(activeLocalName)'"
    }

    fileprivate func handleReadRequest(_ request: CBATTRequest) {
        let data: Data
        switch request.characteristic.uuid {
        case platformCharUUID: data = currentPlatformData
        case telemetryCharUUID: data = currentTelemetryData
        case paCharUUID: data = currentPAData
        default:
            peripheralManager.respond(to: request, withResult: .attributeNotFound)
            return
        }

        if request.offset > data.count {
            peripheralManager.respond(to: request, withResult: .invalidOffset)
            return
        }
        request.value = data.subdata(in: request.offset..<data.count)
        peripheralManager.respond(to: request, withResult: .success)
    }

    fileprivate func handleSubscribe(characteristicUUID: CBUUID) {
        subscribedCentralsCount += 1
        switch characteristicUUID {
        case platformCharUUID where !currentPlatformData.isEmpty:
            if let platformChar { enqueue(payload: currentPlatformData, on: platformChar) }
        case telemetryCharUUID where !currentTelemetryData.isEmpty:
            if let telemetryChar { enqueue(payload: currentTelemetryData, on: telemetryChar) }
        case paCharUUID where !currentPAData.isEmpty:
            if let paChar { enqueue(payload: currentPAData, on: paChar) }
        default:
            break
        }
    }

    fileprivate func handleUnsubscribe() {
        subscribedCentralsCount = max(0, subscribedCentralsCount - 1)
    }

    fileprivate func handleReadyToUpdate() {
        flushQueue()
    }
}

private final class PeripheralDelegateProxy: NSObject, CBPeripheralManagerDelegate {
    weak var owner: BLEPeripheralService?

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        let state = peripheral.state
        Task { @MainActor [weak owner] in
            owner?.handleState(state)
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        Task { @MainActor [weak owner] in
            owner?.handleServiceAdded(error: error)
        }
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        Task { @MainActor [weak owner] in
            owner?.handleAdvertisingStarted(error: error)
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        Task { @MainActor [weak owner] in
            owner?.handleReadRequest(request)
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        let uuid = characteristic.uuid
        Task { @MainActor [weak owner] in
            owner?.handleSubscribe(characteristicUUID: uuid)
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCharacteristic) {
        Task { @MainActor [weak owner] in
            owner?.handleUnsubscribe()
        }
    }

    func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
        Task { @MainActor [weak owner] in
            owner?.handleReadyToUpdate()
        }
    }
}
