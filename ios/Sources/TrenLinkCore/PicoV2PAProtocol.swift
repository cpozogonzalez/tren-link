import Foundation
import zlib

/// Binary framing, CRC32/CRC16 validation, RFC-1950 zlib inflation/deflation,
/// and 3-language (`es`, `gl`, `ja`) notice & Train Status decoding compatible bit-for-bit with
/// `megafonia/pico/main.py`, `megafonia/server.py`, and `android/shared/es/trenlink/pa/Protocol.kt`.
public enum PicoV2Constants {
    public static let companyID: UInt16 = 0xFFFF
    public static let companyIDBytes: [UInt8] = [0xFF, 0xFF]
    /// "TL\x02" — protocol prefix common to PA fragments (`0x04`) and Train Status (`0x05`)
    public static let v2ProtocolPrefix: [UInt8] = [0x54, 0x4C, 0x02]
    /// "TL\x02\x04" — fragmented PA notice frame
    public static let headerBytes: [UInt8] = [0x54, 0x4C, 0x02, 0x04]
    /// "TL\x02\x05" — 15-byte Train Status telemetry frame
    public static let trainStatusHeaderBytes: [UInt8] = [0x54, 0x4C, 0x02, 0x05]
    public static let trainStatusFrameLength = 15
    /// "TL6" prefix for RFC-1950 zlib-compressed multilingual JSON payloads
    public static let compressedPrefix: [UInt8] = [0x54, 0x4C, 0x36]
    public static let maxPayloadPerFrame = 14
    public static let maxFragments = 125
    public static let maxBufferedMessages = 8
    public static let maxDecompressedBytes = 8192
}

public struct PicoDecodedNotice: Identifiable, Codable, Sendable, Equatable {
    public let id: UInt32
    public let rawPayload: String
    public let translations: [String: String]
    public let receivedAt: TimeInterval

    public init(
        id: UInt32,
        rawPayload: String,
        translations: [String: String],
        receivedAt: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.rawPayload = rawPayload
        self.translations = translations
        self.receivedAt = receivedAt
    }

    public func text(for language: PALanguage) -> String? {
        if let value = translations[language.rawValue], !value.isEmpty {
            return value
        }
        if let fallback = translations["es"], !fallback.isEmpty {
            return fallback
        }
        return nil
    }
}

public enum TrainState: UInt8, CaseIterable, Codable, Sendable, Equatable {
    case enMarcha = 0
    case parado = 1
    case detenidoIncidencia = 2
    case llegando = 3
    case enEstacion = 4
    case retrasado = 5

    public var defaultSpeedKmh: Int {
        switch self {
        case .enMarcha: return 250
        case .parado: return 0
        case .detenidoIncidencia: return 0
        case .llegando: return 60
        case .enEstacion: return 0
        case .retrasado: return 180
        }
    }

    public static func fromCode(_ code: UInt8) -> TrainState {
        TrainState(rawValue: code) ?? .enMarcha
    }
}

public struct TrainStatus: Codable, Sendable, Equatable {
    public let seq: Int
    public let state: TrainState
    public let speedKmh: Int
    public let delayMinutes: Int
    public let flags: UInt8
    public let nextStopIndex: UInt8

    public static let flagTSR: UInt8 = 1 << 0
    public static let flagTunnel: UInt8 = 1 << 1
    public static let flagDoorsOpen: UInt8 = 1 << 2

    public init(
        seq: Int,
        state: TrainState,
        speedKmh: Int,
        delayMinutes: Int = 0,
        flags: UInt8 = 0,
        nextStopIndex: UInt8 = 255
    ) {
        self.seq = seq & 0xFFFF
        self.state = state
        self.speedKmh = min(max(0, speedKmh), 500)
        self.delayMinutes = min(max(0, delayMinutes), 999)
        self.flags = flags
        self.nextStopIndex = nextStopIndex
    }

    public var hasSpeedRestriction: Bool {
        (flags & Self.flagTSR) != 0
    }

    public var inTunnel: Bool {
        (flags & Self.flagTunnel) != 0
    }

    public var doorsOpen: Bool {
        (flags & Self.flagDoorsOpen) != 0
    }
}

public enum PicoV2TrainStatusCodec {
    public static func crc16CCITT(_ bytes: [UInt8], length: Int) -> UInt16 {
        var crc: UInt16 = 0xFFFF
        let bound = min(length, bytes.count)
        for i in 0..<bound {
            crc ^= UInt16(bytes[i]) << 8
            for _ in 0..<8 {
                if (crc & 0x8000) != 0 {
                    crc = (crc << 1) ^ 0x1021
                } else {
                    crc = crc << 1
                }
            }
        }
        return crc
    }

    public static func encode(_ status: TrainStatus, includeCompanyID: Bool = true) -> Data {
        var frame = [UInt8](repeating: 0, count: PicoV2Constants.trainStatusFrameLength)
        frame[0] = PicoV2Constants.trainStatusHeaderBytes[0]
        frame[1] = PicoV2Constants.trainStatusHeaderBytes[1]
        frame[2] = PicoV2Constants.trainStatusHeaderBytes[2]
        frame[3] = PicoV2Constants.trainStatusHeaderBytes[3]
        let seq = status.seq & 0xFFFF
        frame[4] = UInt8((seq >> 8) & 0xFF)
        frame[5] = UInt8(seq & 0xFF)
        frame[6] = status.state.rawValue
        let speed = min(max(0, status.speedKmh), 500)
        frame[7] = UInt8((speed >> 8) & 0xFF)
        frame[8] = UInt8(speed & 0xFF)
        let delay = min(max(0, status.delayMinutes), 999)
        frame[9] = UInt8((delay >> 8) & 0xFF)
        frame[10] = UInt8(delay & 0xFF)
        frame[11] = status.flags
        frame[12] = status.nextStopIndex
        let crc = crc16CCITT(frame, length: 13)
        frame[13] = UInt8((crc >> 8) & 0xFF)
        frame[14] = UInt8(crc & 0xFF)

        guard includeCompanyID else {
            return Data(frame)
        }
        var out = Data(PicoV2Constants.companyIDBytes)
        out.append(contentsOf: frame)
        return out
    }

    public static func decode(manufacturerData: Data) -> TrainStatus? {
        let bytes = [UInt8](manufacturerData)
        let frame: [UInt8]
        if bytes.count == PicoV2Constants.trainStatusFrameLength + 2,
           bytes[0] == 0xFF, bytes[1] == 0xFF {
            frame = Array(bytes.dropFirst(2))
        } else if bytes.count == PicoV2Constants.trainStatusFrameLength {
            frame = bytes
        } else {
            return nil
        }

        guard Array(frame[0..<4]) == PicoV2Constants.trainStatusHeaderBytes else {
            return nil
        }
        let expectedCrc = (UInt16(frame[13]) << 8) | UInt16(frame[14])
        guard crc16CCITT(frame, length: 13) == expectedCrc else {
            return nil
        }

        let seq = (Int(frame[4]) << 8) | Int(frame[5])
        let state = TrainState.fromCode(frame[6])
        let speed = (Int(frame[7]) << 8) | Int(frame[8])
        let delay = (Int(frame[9]) << 8) | Int(frame[10])
        let flags = frame[11]
        let nextStopIndex = frame[12]

        return TrainStatus(
            seq: seq,
            state: state,
            speedKmh: speed,
            delayMinutes: delay,
            flags: flags,
            nextStopIndex: nextStopIndex
        )
    }
}

/// Detects any live TrenLink v2 BLE broadcast (`TL\x02`, PA or Train Status) from Pico 2 W
/// or Android Interventor `LocalBleBroadcaster`.
public enum PicoV2PacketDetector {
    public static func isTrenLinkV2(manufacturerData: Data) -> Bool {
        let bytes = [UInt8](manufacturerData)
        if bytes.count >= 6,
           bytes[0] == 0xFF, bytes[1] == 0xFF,
           Array(bytes[2..<5]) == PicoV2Constants.v2ProtocolPrefix {
            return true
        }
        if bytes.count >= 4,
           Array(bytes[0..<3]) == PicoV2Constants.v2ProtocolPrefix {
            return true
        }
        return false
    }
}

public enum PicoZlib {
    public static func crc32Checksum(_ data: Data) -> UInt32 {
        let bytes = [UInt8](data)
        let result = bytes.withUnsafeBufferPointer { buf -> uLong in
            guard let base = buf.baseAddress else { return zlib.crc32(0, nil, 0) }
            return zlib.crc32(0, base, uInt(buf.count))
        }
        return UInt32(truncatingIfNeeded: result)
    }

    /// Standard RFC-1950 zlib inflation matching Python `zlib.compress` & Java `InflaterInputStream`.
    public static func inflateRFC1950(_ compressed: Data, maxBytes: Int = PicoV2Constants.maxDecompressedBytes) -> Data? {
        guard !compressed.isEmpty else { return Data() }
        var stream = z_stream()
        let initStatus = inflateInit_(&stream, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard initStatus == Z_OK else { return nil }
        defer { inflateEnd(&stream) }

        let input = [UInt8](compressed)
        var output = [UInt8](repeating: 0, count: maxBytes)
        var produced = 0

        let status: Int32 = input.withUnsafeBufferPointer { inPtr in
            stream.next_in = UnsafeMutablePointer(mutating: inPtr.baseAddress)
            stream.avail_in = uInt(inPtr.count)

            return output.withUnsafeMutableBufferPointer { outPtr in
                stream.next_out = outPtr.baseAddress
                stream.avail_out = uInt(outPtr.count)
                let rc = zlib.inflate(&stream, Z_FINISH)
                produced = outPtr.count - Int(stream.avail_out)
                return rc
            }
        }

        guard status == Z_STREAM_END, produced < maxBytes else {
            return nil
        }
        return Data(output.prefix(produced))
    }

    /// Standard RFC-1950 zlib compression matching Python `zlib.compress`.
    public static func deflateRFC1950(_ raw: Data) -> Data? {
        var stream = z_stream()
        let initStatus = deflateInit_(&stream, Z_DEFAULT_COMPRESSION, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard initStatus == Z_OK else { return nil }
        defer { deflateEnd(&stream) }

        let input = [UInt8](raw)
        let bound = Int(deflateBound(&stream, uLong(input.count))) + 16
        var output = [UInt8](repeating: 0, count: max(64, bound))
        var produced = 0

        let status: Int32 = input.withUnsafeBufferPointer { inPtr in
            stream.next_in = UnsafeMutablePointer(mutating: inPtr.baseAddress)
            stream.avail_in = uInt(inPtr.count)

            return output.withUnsafeMutableBufferPointer { outPtr in
                stream.next_out = outPtr.baseAddress
                stream.avail_out = uInt(outPtr.count)
                let rc = zlib.deflate(&stream, Z_FINISH)
                produced = outPtr.count - Int(stream.avail_out)
                return rc
            }
        }

        guard status == Z_STREAM_END else { return nil }
        return Data(output.prefix(produced))
    }
}

public enum PicoV2PADecoder {
    /// Decodes either a plain text string (`["es": payload]`) or a JSON object with required `"es"`
    /// and resilient `"es"` fallback for omitted `gl` / `ja` keys. Exact parity with `Protocol.kt`.
    public static func decodeNotice(payload: String) -> [String: String]? {
        if !payload.hasPrefix("{") {
            return ["es": payload]
        }
        guard let jsonData = payload.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let esRaw = raw["es"] as? String else {
            return nil
        }
        let es = esRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !es.isEmpty else { return nil }

        var result: [String: String] = [:]
        for lang in PALanguage.allCases {
            let candidate = (raw[lang.rawValue] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            result[lang.rawValue] = candidate.isEmpty ? esRaw : candidate
        }
        return result
    }
}

/// Stateful fragment reassembler for Pico 2 W BLE v2 Manufacturer Data frames.
/// Handles both raw CoreBluetooth frames (leading `0xFF 0xFF` Company ID) and stripped Android frames.
public final class PicoV2FragmentsAssembler {
    private var buffers: [UInt32: [Data?]] = [:]
    private var insertionOrder: [UInt32] = []

    public init() {}

    public func reset() {
        buffers.removeAll()
        insertionOrder.removeAll()
    }

    public func stripCompanyIDIfNeeded(_ manufacturerData: Data) -> Data? {
        let bytes = [UInt8](manufacturerData)
        if bytes.count >= 13 && bytes.count <= 26,
           bytes[0] == 0xFF, bytes[1] == 0xFF,
           Array(bytes[2..<6]) == PicoV2Constants.headerBytes {
            return Data(bytes.dropFirst(2))
        }
        if bytes.count >= 11 && bytes.count <= 24,
           Array(bytes[0..<4]) == PicoV2Constants.headerBytes {
            return Data(bytes)
        }
        return nil
    }

    public func isPicoV2Frame(manufacturerData: Data) -> Bool {
        stripCompanyIDIfNeeded(manufacturerData) != nil
    }

    public func accept(manufacturerData: Data) -> PicoDecodedNotice? {
        guard let frame = stripCompanyIDIfNeeded(manufacturerData) else { return nil }
        return accept(frame: frame)
    }

    public func accept(frame: Data) -> PicoDecodedNotice? {
        let bytes = [UInt8](frame)
        guard bytes.count >= 11, bytes.count <= 24,
              Array(bytes[0..<4]) == PicoV2Constants.headerBytes else {
            return nil
        }
        let id = (UInt32(bytes[4]) << 24)
            | (UInt32(bytes[5]) << 16)
            | (UInt32(bytes[6]) << 8)
            | UInt32(bytes[7])
        let index = Int(bytes[8])
        let count = Int(bytes[9])
        guard count >= 1, count <= PicoV2Constants.maxFragments,
              index >= 0, index < count else {
            return nil
        }

        if buffers[id] == nil {
            buffers[id] = [Data?](repeating: nil, count: count)
            insertionOrder.append(id)
            while buffers.count > PicoV2Constants.maxBufferedMessages, !insertionOrder.isEmpty {
                let oldest = insertionOrder.removeFirst()
                buffers.removeValue(forKey: oldest)
            }
        }

        guard var parts = buffers[id], parts.count == count else {
            return nil
        }
        parts[index] = Data(bytes[10..<bytes.count])
        buffers[id] = parts

        if parts.contains(where: { $0 == nil }) {
            return nil
        }

        buffers.removeValue(forKey: id)
        insertionOrder.removeAll { $0 == id }

        var assembled = Data()
        for part in parts {
            if let chunk = part {
                assembled.append(chunk)
            }
        }

        guard PicoZlib.crc32Checksum(assembled) == id else {
            return nil
        }

        let contentData: Data
        let assembledBytes = [UInt8](assembled)
        if assembledBytes.count >= 3,
           Array(assembledBytes[0..<3]) == PicoV2Constants.compressedPrefix {
            let compressed = Data(assembledBytes[3..<assembledBytes.count])
            guard let inflated = PicoZlib.inflateRFC1950(compressed) else {
                return nil
            }
            contentData = inflated
        } else {
            contentData = assembled
        }

        guard let payloadString = String(data: contentData, encoding: .utf8),
              let translations = PicoV2PADecoder.decodeNotice(payload: payloadString) else {
            return nil
        }

        return PicoDecodedNotice(
            id: id,
            rawPayload: payloadString,
            translations: translations
        )
    }
}

public enum PicoV2PAEncoder {
    public static func encode(
        translations: [String: String],
        compress: Bool = true,
        includeCompanyID: Bool = true
    ) -> [Data] {
        guard let jsonData = try? JSONSerialization.data(withJSONObject: translations, options: [.sortedKeys]) else {
            return []
        }
        return encode(payloadData: jsonData, compress: compress, includeCompanyID: includeCompanyID)
    }

    public static func encode(
        rawText: String,
        compress: Bool = false,
        includeCompanyID: Bool = true
    ) -> [Data] {
        encode(payloadData: Data(rawText.utf8), compress: compress, includeCompanyID: includeCompanyID)
    }

    public static func encode(
        payloadData: Data,
        compress: Bool,
        includeCompanyID: Bool
    ) -> [Data] {
        let wireData: Data
        if compress, let deflated = PicoZlib.deflateRFC1950(payloadData) {
            var buf = Data(PicoV2Constants.compressedPrefix)
            buf.append(deflated)
            wireData = buf
        } else {
            wireData = payloadData
        }

        let crc = PicoZlib.crc32Checksum(wireData)
        let idBytes: [UInt8] = [
            UInt8((crc >> 24) & 0xFF),
            UInt8((crc >> 16) & 0xFF),
            UInt8((crc >> 8) & 0xFF),
            UInt8(crc & 0xFF)
        ]

        let wireBytes = [UInt8](wireData)
        var chunks: [[UInt8]] = []
        var offset = 0
        while offset < wireBytes.count {
            let end = min(offset + PicoV2Constants.maxPayloadPerFrame, wireBytes.count)
            chunks.append(Array(wireBytes[offset..<end]))
            offset = end
        }
        guard !chunks.isEmpty, chunks.count <= PicoV2Constants.maxFragments else {
            return []
        }

        let countByte = UInt8(chunks.count)
        return chunks.enumerated().map { index, chunk in
            var frame = Data()
            if includeCompanyID {
                frame.append(contentsOf: PicoV2Constants.companyIDBytes)
            }
            frame.append(contentsOf: PicoV2Constants.headerBytes)
            frame.append(contentsOf: idBytes)
            frame.append(UInt8(index))
            frame.append(countByte)
            frame.append(contentsOf: chunk)
            return frame
        }
    }
}
