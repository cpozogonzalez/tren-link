import Foundation
import zlib

/// Binary framing, CRC32 validation, RFC-1950 zlib inflation/deflation,
/// and 6-language notice decoding compatible with Pablo's Pico 2 W BLE v2 broadcaster
/// (`megafonia/pico/main.py`, `megafonia/server.py`, and `android/shared/es/trenlink/pa/Protocol.kt`).
public enum PicoV2Constants {
    public static let companyID: UInt16 = 0xFFFF
    public static let companyIDBytes: [UInt8] = [0xFF, 0xFF]
    /// "TL\x02\x04"
    public static let headerBytes: [UInt8] = [0x54, 0x4C, 0x02, 0x04]
    /// "TL6" prefix for RFC-1950 zlib-compressed 6-language payloads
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

    public func text(for language: AppLanguage) -> String {
        if let value = translations[language.rawValue], !value.isEmpty {
            return value
        }
        return translations["es"] ?? translations.values.first ?? rawPayload
    }

    public func toPAAnnouncement(source: String = "Pico 2 W · BLE v2", stationOrTrainLabel: String = "TrenLink · Megafonía en vivo") -> PAAnnouncement {
        let es = translations["es"] ?? text(for: .es)
        return PAAnnouncement(
            id: "pico-\(id)",
            source: source,
            stationOrTrainLabel: stationOrTrainLabel,
            urgency: .warning,
            textEs: es,
            translations: translations,
            confidence: 0.99,
            timestamp: receivedAt
        )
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

        // Match Protocol.kt `require(size < bytes.size)`: reject truncation or incomplete stream.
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
    /// Decodes either a plain text string (`["es": payload]`) or a 6-language JSON object.
    /// Exact parity with `Protocol.kt`'s `decodeNotice`.
    public static func decodeNotice(payload: String) -> [String: String]? {
        if !payload.hasPrefix("{") {
            return ["es": payload]
        }
        guard let jsonData = payload.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            return nil
        }
        var result: [String: String] = [:]
        for lang in AppLanguage.picoLanguages {
            guard let text = raw[lang.rawValue] as? String,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            result[lang.rawValue] = text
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

    public func frameMetadata(manufacturerData: Data) -> (id: UInt32, index: Int, count: Int)? {
        guard let stripped = stripCompanyIDIfNeeded(manufacturerData) else { return nil }
        let bytes = [UInt8](stripped)
        let id = (UInt32(bytes[4]) << 24) | (UInt32(bytes[5]) << 16) | (UInt32(bytes[6]) << 8) | UInt32(bytes[7])
        let index = Int(bytes[8])
        let count = Int(bytes[9])
        guard count >= 1, count <= PicoV2Constants.maxFragments, index >= 0, index < count else {
            return nil
        }
        return (id, index, count)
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
    /// Encodes a 6-language dictionary into Pico 2 W BLE v2 Manufacturer Data frames.
    /// Set `includeCompanyID: true` to simulate exact CoreBluetooth `CBAdvertisementDataManufacturerDataKey` bytes.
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
