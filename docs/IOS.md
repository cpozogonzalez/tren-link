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

### 2. Visual Web Control Center over Real BLE (`TrenLinkBeaconSim`)
Run from inside `ios/` (or execute `./ios/scripts/start-control-center.sh` from the repository root):
1. Open **TrenLink** on your iPhone (Live Activity starts automatically so you can lock the phone on **Always-On Display** or stay on the Home Screen with **Dynamic Island**).
2. Enable **Airplane Mode** on the iPhone and leave only **Bluetooth** turned on.
3. Launch the macOS Web Control Center & BLE broadcaster:
   ```bash
   cd ios && swift run TrenLinkBeaconSim
   ```
   This wraps the broadcaster in `.build/TrenLinkControlCenter.app` (scoped for macOS Bluetooth privacy) and opens **`http://localhost:8765`** in your browser with a live visual control deck, an interactive iPhone mirror preview, 1-click scenarios, Lock Screen notification launcher with Always-On Display smart alert policy, Dynamic Island sliders, and an Auto-Story demo mode.

### 3. Run Unit Tests
```bash
swift test
```

## Protocol Specification
See [docs/BLE_PROTOCOL.md](BLE_PROTOCOL.md) for GATT UUIDs, 16-byte advertisement layout, and chunked framing details.
