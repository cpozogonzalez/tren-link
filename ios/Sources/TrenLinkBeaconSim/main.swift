import Foundation

#if os(macOS)
import AppKit
import CoreBluetooth
import TrenLinkCore

private struct BroadcastLogItem: Codable {
    let time: String
    let kind: String
    let message: String
}

private struct WebStateResponse: Codable {
    let adapterState: String
    let localName: String
    let connectedClients: Int
    let speedPulseActive: Bool
    let autoStoryActive: Bool
    let notificationPolicy: String
    let currentEvent: RemoteControlEvent
    let logs: [BroadcastLogItem]
}

private struct PolicyRequest: Decodable {
    let policy: String
}

private struct ScenarioRequest: Decodable {
    let scenario: String
}

private struct NotifyRequest: Decodable {
    let title: String
    let body: String
    let urgency: String?
    let accentStyle: String?
    let compactRightText: String?
    let updateLiveActivity: Bool?
    let forceNotification: Bool?
}

private struct LiveActivityPatchRequest: Decodable {
    let lineCode: String?
    let headline: String?
    let nextStopName: String?
    let etaMinutes: Int?
    let speedKmh: Int?
    let progress: Double?
    let inTunnel: Bool?
    let ltvActive: Bool?
    let doorsSide: String?
    let displayMode: String?
    let compactRightText: String?
    let accentStyle: String?
}

private struct PARequest: Decodable {
    let text: String
    let urgency: String?
    let sendNotification: Bool?
}

final class BeaconSimulatorController: NSObject, CBPeripheralManagerDelegate {
    private let serviceUUID = CBUUID(string: TrenLinkBLE.serviceUUID)
    private let platformCharUUID = CBUUID(string: TrenLinkBLE.platformCharacteristicUUID)
    private let telemetryCharUUID = CBUUID(string: TrenLinkBLE.telemetryCharacteristicUUID)
    private let paCharUUID = CBUUID(string: TrenLinkBLE.paCharacteristicUUID)
    private let controlCharUUID = CBUUID(string: TrenLinkBLE.controlCharacteristicUUID)

    private let bleQueue = DispatchQueue(label: "com.trenlink.beaconsim.ble")
    private var peripheralManager: CBPeripheralManager!
    private var platformChar: CBMutableCharacteristic!
    private var telemetryChar: CBMutableCharacteristic!
    private var paChar: CBMutableCharacteristic!
    private var controlChar: CBMutableCharacteristic!

    private var currentPlatformData = Data()
    private var currentTelemetryData = Data()
    private var currentPAData = Data()
    private var currentControlData = Data()
    private var currentControlEvent = DemoScenarios.controlSolTunnelLTV()
    private var notificationPolicy = "smart" // "smart" | "always" | "never"

    private var currentLocalName = "TL-ATO-V4"
    private var adapterStateLabel = "Initializing..."
    private var serviceAdded = false
    private var subscribedCentralIds: Set<UUID> = []
    private var broadcastLogs: [BroadcastLogItem] = []

    private var pendingNotifications: [(data: Data, characteristic: CBMutableCharacteristic)] = []
    private var speedPulseTimer: DispatchSourceTimer?
    private var speedPulseTick = 0
    private var storyTimer: DispatchSourceTimer?
    private var storyStep = 0

    private let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    override init() {
        super.init()
        self.peripheralManager = CBPeripheralManager(delegate: self, queue: bleQueue)
        if let cData = try? JSONEncoder().encode(currentControlEvent) {
            currentControlData = cData
        }
    }

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        switch peripheral.state {
        case .poweredOn:
            adapterStateLabel = "Bluetooth Ready"
            appendLog(kind: "BLE", message: "Bluetooth adapter powered on. Registering TrenLink GATT service.")
            setupServiceIfNeeded()
        case .unauthorized:
            adapterStateLabel = "Unauthorized"
            appendLog(kind: "Error", message: "Bluetooth permission denied in macOS System Settings.")
        case .poweredOff:
            adapterStateLabel = "Powered Off"
            appendLog(kind: "Error", message: "Bluetooth is powered off on this Mac.")
        case .unsupported:
            adapterStateLabel = "Unsupported"
            appendLog(kind: "Error", message: "BLE peripheral mode is not supported on this hardware.")
        default:
            adapterStateLabel = "State \(peripheral.state.rawValue)"
        }
    }

    private func setupServiceIfNeeded() {
        guard !serviceAdded else { return }
        serviceAdded = true

        platformChar = CBMutableCharacteristic(type: platformCharUUID, properties: [.read, .notify], value: nil, permissions: [.readable])
        telemetryChar = CBMutableCharacteristic(type: telemetryCharUUID, properties: [.read, .notify], value: nil, permissions: [.readable])
        paChar = CBMutableCharacteristic(type: paCharUUID, properties: [.read, .notify], value: nil, permissions: [.readable])
        controlChar = CBMutableCharacteristic(type: controlCharUUID, properties: [.read, .notify], value: nil, permissions: [.readable])

        let service = CBMutableService(type: serviceUUID, primary: true)
        service.characteristics = [platformChar, telemetryChar, paChar, controlChar]

        let encoder = JSONEncoder()
        currentPlatformData = (try? encoder.encode(DemoScenarios.atochaConfirmed())) ?? Data()
        currentTelemetryData = (try? encoder.encode(DemoScenarios.solTunnelLTV())) ?? Data()
        currentPAData = (try? encoder.encode(DemoScenarios.nextStopSolPA())) ?? Data()
        currentControlData = (try? encoder.encode(currentControlEvent)) ?? Data()

        peripheralManager.add(service)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error {
            appendLog(kind: "Error", message: "Failed adding GATT service: \(error.localizedDescription)")
            return
        }
        startAdvertising(localName: currentLocalName)
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        if let error {
            appendLog(kind: "Error", message: "Advertising error: \(error.localizedDescription)")
            return
        }
        appendLog(kind: "BLE", message: "Broadcasting beacon '\(currentLocalName)'. Ready for iPhone.")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        let sourceData: Data
        switch request.characteristic.uuid {
        case platformCharUUID: sourceData = currentPlatformData
        case telemetryCharUUID: sourceData = currentTelemetryData
        case paCharUUID: sourceData = currentPAData
        case controlCharUUID: sourceData = currentControlData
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
        let isNew = !subscribedCentralIds.contains(central.identifier)
        subscribedCentralIds.insert(central.identifier)
        if isNew {
            appendLog(kind: "iPhone", message: "iPhone subscribed (\(subscribedCentralIds.count) active)")
        }

        switch characteristic.uuid {
        case platformCharUUID where !currentPlatformData.isEmpty:
            enqueueNotify(payload: currentPlatformData, on: platformChar)
        case telemetryCharUUID where !currentTelemetryData.isEmpty:
            enqueueNotify(payload: currentTelemetryData, on: telemetryChar)
        case paCharUUID where !currentPAData.isEmpty:
            enqueueNotify(payload: currentPAData, on: paChar)
        case controlCharUUID where !currentControlData.isEmpty:
            enqueueNotify(payload: currentControlData, on: controlChar)
        default:
            break
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCentral) {
        // Keep subscribed count accurate only when central disconnects/unsubscribes
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCharacteristic) {
        subscribedCentralIds.remove(central.identifier)
        appendLog(kind: "iPhone", message: "iPhone unsubscribed from \(characteristic.uuid.uuidString.prefix(8))")
    }

    func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
        flushPendingNotifications()
    }

    private func startAdvertising(localName: String) {
        currentLocalName = localName
        guard peripheralManager.state == .poweredOn else { return }
        if peripheralManager.isAdvertising {
            peripheralManager.stopAdvertising()
        }
        peripheralManager.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [serviceUUID],
            CBAdvertisementDataLocalNameKey: localName
        ])
    }

    private func enqueueNotify(payload: Data, on characteristic: CBMutableCharacteristic?) {
        guard let characteristic, peripheralManager.state == .poweredOn else { return }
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

    private func appendLog(kind: String, message: String) {
        let entry = BroadcastLogItem(time: timeFormatter.string(from: Date()), kind: kind, message: message)
        broadcastLogs.insert(entry, at: 0)
        if broadcastLogs.count > 25 {
            broadcastLogs.removeLast(broadcastLogs.count - 25)
        }
        print("[\(entry.kind)] \(entry.message)")
    }

    // MARK: - Unified Emit Methods

    func emitPlatform(_ payload: PlatformBeaconPayload, localName: String) {
        bleQueue.async {
            if let data = try? JSONEncoder().encode(payload) {
                self.currentPlatformData = data
                self.startAdvertising(localName: localName)
                self.enqueueNotify(payload: data, on: self.platformChar)
                self.appendLog(kind: "Platform", message: "\(payload.stationName) Track \(payload.platform) -> \(payload.incomingLineCode)")
            }
        }
    }

    func emitTelemetry(_ payload: OnboardTelemetryPayload, localName: String) {
        bleQueue.async {
            if let data = try? JSONEncoder().encode(payload) {
                self.currentTelemetryData = data
                self.startAdvertising(localName: localName)
                self.enqueueNotify(payload: data, on: self.telemetryChar)
                self.appendLog(kind: "Onboard", message: "\(payload.lineCode) #\(payload.trainNumber) · \(payload.speedKmh) km/h")
            }
        }
    }

    func emitPA(_ payload: PAAnnouncement) {
        bleQueue.async {
            if let data = try? JSONEncoder().encode(payload) {
                self.currentPAData = data
                self.enqueueNotify(payload: data, on: self.paChar)
                self.appendLog(kind: "Live PA", message: "[\(payload.urgency.label)] \(payload.text(for: .en))")
            }
        }
    }

    func emitControl(_ event: RemoteControlEvent, localName: String? = nil) {
        bleQueue.async {
            var patched = event
            if patched.notificationPolicy == nil || patched.notificationPolicy == "smart" {
                patched.notificationPolicy = self.notificationPolicy
            }
            self.currentControlEvent = patched
            if let data = try? JSONEncoder().encode(patched) {
                self.currentControlData = data
                if let localName, localName != self.currentLocalName {
                    self.startAdvertising(localName: localName)
                }
                self.enqueueNotify(payload: data, on: self.controlChar)
                self.appendLog(kind: "Control", message: "\(patched.lineCode) · \(patched.headline) [\(patched.accentStyle)]")
            }
        }
    }

    func triggerScenario(_ name: String) {
        switch name {
        case "atocha_confirmed":
            emitPlatform(DemoScenarios.atochaConfirmed(), localName: "TL-ATO-V4")
            emitControl(DemoScenarios.controlAtochaConfirmed(), localName: "TL-ATO-V4")
        case "atocha_track_change":
            emitPlatform(DemoScenarios.atochaTrackChange(), localName: "TL-ATO-CHG")
            emitPA(DemoScenarios.trackChangePA())
            emitControl(DemoScenarios.controlAtochaTrackChange(), localName: "TL-ATO-CHG")
        case "sol_tunnel_ltv":
            emitTelemetry(DemoScenarios.solTunnelLTV(), localName: "TL-C4a-SOL")
            emitControl(DemoScenarios.controlSolTunnelLTV(), localName: "TL-C4a-SOL")
        case "ave_s103":
            emitTelemetry(DemoScenarios.aveS103Telemetry(), localName: "TL-AVE-103")
            emitControl(DemoScenarios.controlAVES103(), localName: "TL-AVE-103")
        case "pa_track_change":
            let pa = DemoScenarios.trackChangePA()
            emitPA(pa)
            emitControl(DemoScenarios.controlPAAnnouncement(pa))
        case "pa_ltv":
            let pa = DemoScenarios.ltvTunnelPA()
            emitPA(pa)
            emitControl(DemoScenarios.controlPAAnnouncement(pa))
        case "pa_next_stop":
            let pa = DemoScenarios.nextStopSolPA()
            emitPA(pa)
            emitControl(DemoScenarios.controlPAAnnouncement(pa))
        case "pa_ave_cafe":
            let pa = DemoScenarios.aveCafePA()
            emitPA(pa)
            emitControl(DemoScenarios.controlPAAnnouncement(pa))
        default:
            break
        }
    }

    func toggleSpeedPulse() {
        bleQueue.async { [weak self] in
            guard let self else { return }
            if let timer = self.speedPulseTimer {
                timer.cancel()
                self.speedPulseTimer = nil
                self.appendLog(kind: "Pulse", message: "Dynamic speed pulse stopped.")
                return
            }

            self.appendLog(kind: "Pulse", message: "Dynamic speed pulse started (2s interval).")
            let timer = DispatchSource.makeTimerSource(queue: self.bleQueue)
            timer.schedule(deadline: .now(), repeating: 2.0)
            timer.setEventHandler { [weak self] in
                guard let self else { return }
                self.speedPulseTick += 1
                let speeds = [38, 42, 44, 41, 35, 45, 43]
                let newSpeed = speeds[self.speedPulseTick % speeds.count]
                var ev = self.currentControlEvent
                ev.timestamp = Date().timeIntervalSince1970
                ev.speedKmh = newSpeed
                ev.progress = min(0.95, max(0.1, ev.progress + 0.04))
                ev.compactRightText = "\(ev.etaMinutes)m · \(newSpeed)"
                ev.sendNotification = false
                self.currentControlEvent = ev
                if let data = try? JSONEncoder().encode(ev) {
                    self.currentControlData = data
                    self.enqueueNotify(payload: data, on: self.controlChar)
                }
            }
            self.speedPulseTimer = timer
            timer.resume()
        }
    }

    func toggleAutoStory() {
        bleQueue.async { [weak self] in
            guard let self else { return }
            if let timer = self.storyTimer {
                timer.cancel()
                self.storyTimer = nil
                self.appendLog(kind: "Story", message: "Auto-Story demo stopped.")
                return
            }
            self.storyStep = 0
            self.appendLog(kind: "Story", message: "Auto-Story demo started (steps every 6s).")
            let sequence = ["atocha_confirmed", "atocha_track_change", "sol_tunnel_ltv", "pa_next_stop", "ave_s103"]
            let timer = DispatchSource.makeTimerSource(queue: self.bleQueue)
            timer.schedule(deadline: .now(), repeating: 6.0)
            timer.setEventHandler { [weak self] in
                guard let self else { return }
                let scenario = sequence[self.storyStep % sequence.count]
                self.storyStep += 1
                self.triggerScenario(scenario)
            }
            self.storyTimer = timer
            timer.resume()
        }
    }

    // MARK: - HTTP Request Handling

    func handleHTTP(_ request: HTTPRequestPayload) -> (status: Int, contentType: String, body: Data) {
        if request.method == "OPTIONS" {
            return (204, "text/plain", Data())
        }
        if request.method == "GET" && request.path == "/" {
            return (200, "text/html; charset=utf-8", Data(WebDashboardHTML.page.utf8))
        }
        if request.method == "GET" && request.path == "/api/state" {
            return (200, "application/json", encodedStateJSON())
        }
        if request.method == "POST" {
            switch request.path {
            case "/api/scenario":
                if let req = try? JSONDecoder().decode(ScenarioRequest.self, from: request.body) {
                    triggerScenario(req.scenario)
                }
                return (200, "application/json", encodedStateJSON())
            case "/api/notify":
                if let req = try? JSONDecoder().decode(NotifyRequest.self, from: request.body) {
                    let urgency = PAUrgency(rawValue: req.urgency ?? "info") ?? .info
                    var ev = bleQueue.sync { currentControlEvent }
                    ev = RemoteControlEvent(
                        id: "NOTIF-\(Int(Date().timeIntervalSince1970))-\(Int.random(in: 100...999))",
                        timestamp: Date().timeIntervalSince1970,
                        displayMode: req.updateLiveActivity == false ? ev.displayMode : (urgency == .critical ? "platform" : ev.displayMode),
                        accentStyle: req.accentStyle ?? (urgency == .critical ? "red" : (urgency == .warning ? "amber" : "purple")),
                        lineCode: ev.lineCode,
                        trainNumber: ev.trainNumber,
                        destination: ev.destination,
                        serviceTitle: ev.serviceTitle,
                        headline: req.updateLiveActivity == false ? ev.headline : req.title,
                        subheadline: req.updateLiveActivity == false ? ev.subheadline : req.body,
                        nextStopName: ev.nextStopName,
                        etaMinutes: ev.etaMinutes,
                        speedKmh: ev.speedKmh,
                        progress: ev.progress,
                        ltvActive: urgency == .warning ? true : ev.ltvActive,
                        ltvLimitKmh: ev.ltvLimitKmh,
                        ltvReason: urgency == .warning ? req.body : ev.ltvReason,
                        delayMinutes: ev.delayMinutes,
                        doorsSide: ev.doorsSide,
                        inTunnel: ev.inTunnel,
                        compactRightText: req.compactRightText ?? ev.compactRightText,
                        latestPASubtitle: ev.latestPASubtitle,
                        platformAlert: urgency == .critical ? req.body : "",
                        sendNotification: true,
                        notificationPolicy: (req.forceNotification ?? true) ? "always" : bleQueue.sync { notificationPolicy },
                        notificationTitle: req.title,
                        notificationBody: req.body,
                        urgency: urgency
                    )
                    emitControl(ev)
                }
                return (200, "application/json", encodedStateJSON())
            case "/api/policy":
                if let req = try? JSONDecoder().decode(PolicyRequest.self, from: request.body) {
                    let normalized = req.policy.lowercased()
                    if ["smart", "always", "never"].contains(normalized) {
                        bleQueue.sync {
                            self.notificationPolicy = normalized
                            self.appendLog(kind: "Policy", message: "Alert policy set to '\(normalized)'")
                        }
                    }
                }
                return (200, "application/json", encodedStateJSON())
            case "/api/live-activity":
                if let req = try? JSONDecoder().decode(LiveActivityPatchRequest.self, from: request.body) {
                    var ev = bleQueue.sync { currentControlEvent }
                    ev.timestamp = Date().timeIntervalSince1970
                    if let v = req.lineCode { ev.lineCode = v }
                    if let v = req.headline { ev.headline = v }
                    if let v = req.nextStopName { ev.nextStopName = v }
                    if let v = req.etaMinutes { ev.etaMinutes = v }
                    if let v = req.speedKmh { ev.speedKmh = v }
                    if let v = req.progress { ev.progress = v }
                    if let v = req.inTunnel { ev.inTunnel = v }
                    if let v = req.ltvActive { ev.ltvActive = v }
                    if let v = req.doorsSide { ev.doorsSide = v }
                    if let v = req.displayMode { ev.displayMode = v }
                    if let v = req.compactRightText { ev.compactRightText = v }
                    if let v = req.accentStyle { ev.accentStyle = v }
                    ev.subheadline = "In \(ev.etaMinutes) min · Doors \(ev.doorsSide)"
                    ev.sendNotification = false
                    emitControl(ev)
                }
                return (200, "application/json", encodedStateJSON())
            case "/api/pa":
                if let req = try? JSONDecoder().decode(PARequest.self, from: request.body) {
                    let urgency = PAUrgency(rawValue: req.urgency ?? "info") ?? .info
                    let pa = PAAnnouncement(
                        id: "PA-WEB-\(Int(Date().timeIntervalSince1970))",
                        source: "Web Control Center · BLE",
                        stationOrTrainLabel: "Live PA · BLE",
                        urgency: urgency,
                        textEs: req.text,
                        translations: [
                            "en": req.text,
                            "fr": "[BLE Live] \(req.text)",
                            "de": "[BLE Live] \(req.text)",
                            "ar": "[BLE Live] \(req.text)",
                            "zh": "[BLE Live] \(req.text)",
                            "uk": "[BLE Live] \(req.text)"
                        ],
                        confidence: 0.99
                    )
                    emitPA(pa)
                    emitControl(DemoScenarios.controlPAAnnouncement(pa, sendNotification: req.sendNotification ?? true))
                }
                return (200, "application/json", encodedStateJSON())
            case "/api/pulse":
                toggleSpeedPulse()
                return (200, "application/json", encodedStateJSON())
            case "/api/story":
                toggleAutoStory()
                return (200, "application/json", encodedStateJSON())
            default:
                break
            }
        }
        return (404, "application/json", Data("{\"error\":\"Not found\"}".utf8))
    }

    private func encodedStateJSON() -> Data {
        let snapshot: WebStateResponse = bleQueue.sync {
            WebStateResponse(
                adapterState: adapterStateLabel,
                localName: currentLocalName,
                connectedClients: subscribedCentralIds.count,
                speedPulseActive: speedPulseTimer != nil,
                autoStoryActive: storyTimer != nil,
                notificationPolicy: notificationPolicy,
                currentEvent: currentControlEvent,
                logs: broadcastLogs
            )
        }
        return (try? JSONEncoder().encode(snapshot)) ?? Data("{}".utf8)
    }
}

final class ControlCenterAppDelegate: NSObject, NSApplicationDelegate {
    private let port: UInt16
    private let noOpen: Bool
    private var controller: BeaconSimulatorController?
    private var webServer: WebControlServer?
    private var statusItem: NSStatusItem?

    init(port: UInt16, noOpen: Bool) {
        self.port = port
        self.noOpen = noOpen
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = BeaconSimulatorController()
        self.controller = controller

        let webServer = WebControlServer(port: port) { req in
            controller.handleHTTP(req)
        }
        self.webServer = webServer

        do {
            try webServer.start()
            if !noOpen, let url = URL(string: "http://localhost:\(port)") {
                NSWorkspace.shared.open(url)
            }
        } catch {
            print("[Web] Failed to start server on port \(port): \(error.localizedDescription)")
        }

        setupMenuBar()
    }

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "TrenLink BLE"
        let menu = NSMenu()
        let openItem = NSMenuItem(title: "Open Control Center (http://localhost:\(port))", action: #selector(openDashboard), keyEquivalent: "o")
        openItem.target = self
        menu.addItem(openItem)
        menu.addItem(NSMenuItem.separator())
        let quitItem = NSMenuItem(title: "Quit TrenLink Control Center", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        item.menu = menu
        self.statusItem = item
    }

    @objc private func openDashboard() {
        if let url = URL(string: "http://localhost:\(port)") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        webServer?.stop()
        NSApplication.shared.terminate(nil)
    }
}

enum AppBundleLauncher {
    static func launchBundledApp(port: UInt16, noOpen: Bool) -> Never {
        let fm = FileManager.default
        let exePath = Bundle.main.executablePath ?? CommandLine.arguments[0]
        let appURL = resolveAppBundleURL(fromExecutable: exePath)
        let contentsURL = appURL.appendingPathComponent("Contents")
        let macOSURL = contentsURL.appendingPathComponent("MacOS")
        let targetBinaryURL = macOSURL.appendingPathComponent("TrenLinkControlCenter")
        let plistURL = contentsURL.appendingPathComponent("Info.plist")

        // Stop any previous instance so the port and BLE service stay clean
        _ = runProcess("/usr/bin/pkill", args: ["-x", "TrenLinkControlCenter"])
        Thread.sleep(forTimeInterval: 0.25)

        do {
            try fm.createDirectory(at: macOSURL, withIntermediateDirectories: true)
            if fm.fileExists(atPath: targetBinaryURL.path) {
                try fm.removeItem(at: targetBinaryURL)
            }
            try fm.copyItem(at: URL(fileURLWithPath: exePath), to: targetBinaryURL)
            try fm.setAttributes([.posixPermissions: NSNumber(value: 0o755)], ofItemAtPath: targetBinaryURL.path)

            let plist = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0">
            <dict>
                <key>CFBundleIdentifier</key>
                <string>com.trenlink.controlcenter</string>
                <key>CFBundleName</key>
                <string>TrenLink Control Center</string>
                <key>CFBundleDisplayName</key>
                <string>TrenLink Control Center</string>
                <key>CFBundleExecutable</key>
                <string>TrenLinkControlCenter</string>
                <key>CFBundlePackageType</key>
                <string>APPL</string>
                <key>CFBundleShortVersionString</key>
                <string>1.0</string>
                <key>CFBundleVersion</key>
                <string>1</string>
                <key>LSUIElement</key>
                <true/>
                <key>NSBluetoothAlwaysUsageDescription</key>
                <string>TrenLink Control Center uses Bluetooth Low Energy (BLE) to broadcast live transit alerts and telemetry to the TrenLink iOS app.</string>
                <key>NSBluetoothPeripheralUsageDescription</key>
                <string>TrenLink Control Center acts as a BLE peripheral to communicate with the TrenLink iOS app.</string>
            </dict>
            </plist>
            """
            try plist.write(to: plistURL, atomically: true, encoding: .utf8)

            let signStatus = runProcess("/usr/bin/codesign", args: ["--force", "--deep", "--sign", "-", appURL.path])
            if signStatus != 0 {
                print("[Launch] Warning: ad-hoc codesign returned status \(signStatus)")
            }

            var openArgs = ["-n", appURL.path, "--args", "--port", "\(port)"]
            if noOpen {
                openArgs.append("--no-open")
            }
            let openStatus = runProcess("/usr/bin/open", args: openArgs)
            if openStatus == 0 {
                print("""
                [TrenLink] Launched TrenLink Control Center app -> http://localhost:\(port)
                [TrenLink] macOS Bluetooth privacy is scoped to TrenLinkControlCenter.app (not Terminal).
                [TrenLink] Use the 'TrenLink BLE' icon in the macOS menu bar to open or quit.
                """)
                exit(0)
            } else {
                print("[Launch] Failed to open app bundle (status \(openStatus)).")
                exit(1)
            }
        } catch {
            print("[Launch] Error creating TrenLinkControlCenter.app: \(error.localizedDescription)")
            exit(1)
        }
    }

    private static func resolveAppBundleURL(fromExecutable exePath: String) -> URL {
        var url = URL(fileURLWithPath: exePath).resolvingSymlinksInPath()
        while url.path != "/" {
            if url.lastPathComponent == ".build" {
                return url.appendingPathComponent("TrenLinkControlCenter.app")
            }
            url.deleteLastPathComponent()
        }
        return URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/TrenLinkControlCenter.app")
    }

    @discardableResult
    private static func runProcess(_ launchPath: String, args: [String]) -> Int32 {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: launchPath)
        task.arguments = args
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
            task.waitUntilExit()
            return task.terminationStatus
        } catch {
            return -1
        }
    }
}

@main
struct TrenLinkBeaconSimCLI {
    static func main() {
        let args = CommandLine.arguments
        let noOpen = args.contains("--no-open")
        let direct = args.contains("--direct")
        var port: UInt16 = 8765
        if let portIdx = args.firstIndex(of: "--port"), portIdx + 1 < args.count, let parsed = UInt16(args[portIdx + 1]) {
            port = parsed
        }

        let isInsideAppBundle = Bundle.main.bundlePath.hasSuffix(".app")
        if !isInsideAppBundle && !direct {
            AppBundleLauncher.launchBundledApp(port: port, noOpen: noOpen)
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = ControlCenterAppDelegate(port: port, noOpen: noOpen)
        app.delegate = delegate
        app.run()
    }
}

#else
@main
struct StubMain {
    static func main() {}
}
#endif
