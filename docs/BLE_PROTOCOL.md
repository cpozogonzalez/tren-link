# TrenLink BLE Protocol (`TrenLinkBLE`)

TrenLink uses **Bluetooth Low Energy (BLE)** to deliver critical passenger information on station platforms and onboard commuter and high-speed trains without relying on cellular 4G/5G or Wi-Fi connectivity.

## 1. GATT Identifiers

| Component | UUID | Properties | Description |
| :--- | :--- | :--- | :--- |
| **TrenLink Service** | `7E310001-5245-4E46-4542-4C454C494E4B` | Primary Service | Primary service advertised by station and onboard beacons. |
| **Platform Verification** | `7E310002-5245-4E46-4542-4C454C494E4B` | `read`, `notify` | `PlatformBeaconPayload` JSON with incoming train line, track number, and platform reassignments. |
| **Onboard Telemetry** | `7E310003-5245-4E46-4542-4C454C494E4B` | `read`, `notify` | `OnboardTelemetryPayload` JSON with speed, Adif TSR advisories, car occupancy, restrooms, climate, and upcoming stops. |
| **Live PA Captions** | `7E310004-5245-4E46-4542-4C454C494E4B` | `read`, `notify` | `PAAnnouncement` JSON with Whisper transcription and 7-language translations (`es`, `en`, `fr`, `de`, `ar`, `zh`, `uk`). |

## 2. Connectionless Compact Advertisement (`ManufacturerData`, 16 bytes)

Designed for embedded hardware beacons (ESP32 / nRF52) broadcasting passive advertisements without requiring pairing or a GATT connection:

| Bytes | Field | Format | Example |
| :--- | :--- | :--- | :--- |
| `0..1` | Company ID | `UInt16` LE | `0xFFFF` (prototype) |
| `2..3` | Magic | ASCII | `0x54 0x4C` (`"TL"`) |
| `4` | Protocol version | `UInt8` | `0x01` |
| `5` | Beacon kind | `UInt8` | `0x01` platform, `0x02` Cercanías, `0x03` AVE/LD, `0x04` PA |
| `6` | Line code | `UInt8` | `1..10` (`C-1`..`C-10`), `14` (`C-4a`), `103` (`AVE S-103`) |
| `7..8` | Train number | `UInt16` BE | `27252` or `3102` |
| `9` | Track (`0` onboard) | `UInt8` | `4` |
| `10..11` | Speed (km/h) | `UInt16` BE | `42` or `162` |
| `12` | Flags bitmask | `UInt8` | `bit0`: TSR active, `bit1`: track change, `bit2`: urgent PA, `bit3`: tunnel |
| `13` | Car (`0` platform) | `UInt8` | `3` |
| `14..15` | ADIF station code | `UInt16` BE | `18000` (Atocha), `17000` (Chamartín) |

> **Apple platform note:** `CBPeripheralManager` on iOS/macOS does not allow injecting custom `ManufacturerData`, so both `TrenLinkBeaconSim` (macOS) and `BeaconEmitterView` (2nd iPhone) advertise the `Service UUID` plus a compact `LocalName` (`TL-...`) and deliver full JSON payloads via GATT (`read` + `notify`). `BLECentralService` handles both modes transparently.

## 3. Chunked Framing (`BLEChunkCodec`)

Because standard BLE notifications are constrained by ATT MTU (~185 bytes), JSON payloads larger than 150–160 bytes (such as 7-language PA captions or 8-car telemetry) are split with a 4-byte header:

```
[0x54 ('T'), 0x4C ('L'), chunkIndex (0..N-1), totalChunks (N)] + JSON slice
```

The receiver (`BLEChunkAssembler`) reassembles fragments even when delivered out of order prior to JSON decoding.
