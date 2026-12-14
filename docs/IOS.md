# TrenLink

Functional iOS prototype (**iOS 17+**) replicating a modern **Renfe / Cercanías** mobile experience enhanced with **Bluetooth Low Energy (BLE) beacon reception**, **Live Activities**, **real-time multilingual PA captions**, and **Renfe Open Data (GTFS-RT)** integration.

## Key Capabilities

1. **Platform BLE Verification (`Home`)**
   - Instant confirmation (`THIS IS YOUR TRAIN · PLATFORM 4`) or visual + haptic warning on last-minute track changes (`NOT YOUR TRAIN · reassigned to Platform 6` at Madrid-Atocha Cercanías).
   - Live departure and incident feed from `https://gtfsrt.renfe.com/` (`vehicle_positions.json`, `trip_updates.json`, `alerts.json`) with offline/BLE fallback inside tunnels.

2. **Onboard Experience & Live Activity (`Onboard`)**
   - Supports commuter trains (**465 Civia**, Sol Tunnel) and high-speed rail (**AVE S-103**).
   - Live speedometer with contextual **Adif Temporary Speed Restriction (TSR)** cards, per-car occupancy with BLE car detection, restroom availability, HVAC status, café bar, PlayRenfe/Wi-Fi, upcoming stops timeline, and **Lock Screen / Dynamic Island Live Activity**.

3. **Real-Time Multilingual PA Captions (`Live PA`)**
   - Receives transcribed and translated station/onboard announcements over BLE in **7 languages** (`ES`, `EN`, `FR`, `DE`, `AR`, `ZH`, `UK`), with a global floating banner, full-screen high-contrast mode, and `AVSpeechSynthesizer` audio playback.

4. **Commuter Network Map (`Map`)**
   - Interactive `MapKit` view of Madrid commuter corridors, underground tunnel segments, ADIF station metadata, and live GTFS-RT train markers.

5. **BLE Lab & Built-In Broadcasters (`BLE · Lab`)**
   - 1-tap demo scenarios and a **"Simulate Tunnel / No Cellular Signal"** toggle.
   - Real `CoreBluetooth` scanner with RSSI, estimated distance, and live decoded packet inspector.
   - Built-in **2nd iPhone BLE Beacon Broadcaster** mode plus a macOS CLI broadcaster (`TrenLinkBeaconSim`).

## Project Setup & Testing

Ejecuta estos comandos desde la carpeta `ios/`.

### 1. Generate the Xcode project (unsigned)
```bash
xcodegen generate
open TrenLink.xcodeproj
```
The project is intentionally configured without signing identities or team IDs (`CODE_SIGNING_ALLOWED = NO`). To install onto a physical iPhone, select your personal signing team locally inside Xcode (**Signing & Capabilities**) for `TrenLink` and `TrenLinkLiveActivity`.

### 2. Test Real BLE in Airplane Mode from macOS (`TrenLinkBeaconSim`)
1. Enable **Airplane Mode** on the iPhone and leave only **Bluetooth** turned on.
2. Run the macOS BLE beacon broadcaster:
   ```bash
   swift run TrenLinkBeaconSim
   ```
3. Open **TrenLink** on the iPhone to automatically receive platform confirmations, track changes, onboard tunnel telemetry, and live PA captions over BLE.

### 3. Run Unit Tests
```bash
swift test
```

## Protocol Specification
See [docs/BLE_PROTOCOL.md](BLE_PROTOCOL.md) for GATT UUIDs, 16-byte advertisement layout, and chunked framing details.
