import Foundation

public enum TrenLinkBLE {
    public static let serviceUUID = "7E310001-5245-4E46-4542-4C454C494E4B"
    public static let platformCharacteristicUUID = "7E310002-5245-4E46-4542-4C454C494E4B"
    public static let telemetryCharacteristicUUID = "7E310003-5245-4E46-4542-4C454C494E4B"
    public static let paCharacteristicUUID = "7E310004-5245-4E46-4542-4C454C494E4B"
    public static let controlCharacteristicUUID = "7E310005-5245-4E46-4542-4C454C494E4B"

    public static let manufacturerCompanyID: UInt16 = 0xFFFF
    public static let magicBytes: [UInt8] = [0x54, 0x4C] // "TL"
    public static let protocolVersion: UInt8 = 0x01
}

public enum CompactBeaconKind: UInt8, Codable, Sendable, Equatable {
    case platform = 0x01
    case trainCercanias = 0x02
    case trainLargaDistancia = 0x03
    case paAlert = 0x04
}

public struct CompactBeaconAdvertisement: Sendable, Equatable {
    public var kind: CompactBeaconKind
    public var lineCodeByte: UInt8
    public var trainNumber: UInt16
    public var platformNumber: UInt8
    public var speedKmh: UInt16
    public var ltvActive: Bool
    public var platformChanged: Bool
    public var paUrgent: Bool
    public var inTunnel: Bool
    public var carNumber: UInt8
    public var stationCodeShort: UInt16

    public init(
        kind: CompactBeaconKind,
        lineCodeByte: UInt8,
        trainNumber: UInt16,
        platformNumber: UInt8,
        speedKmh: UInt16,
        ltvActive: Bool,
        platformChanged: Bool,
        paUrgent: Bool,
        inTunnel: Bool,
        carNumber: UInt8,
        stationCodeShort: UInt16
    ) {
        self.kind = kind
        self.lineCodeByte = lineCodeByte
        self.trainNumber = trainNumber
        self.platformNumber = platformNumber
        self.speedKmh = speedKmh
        self.ltvActive = ltvActive
        self.platformChanged = platformChanged
        self.paUrgent = paUrgent
        self.inTunnel = inTunnel
        self.carNumber = carNumber
        self.stationCodeShort = stationCodeShort
    }

    public var flagsBitmask: UInt8 {
        var flags: UInt8 = 0
        if ltvActive { flags |= 1 << 0 }
        if platformChanged { flags |= 1 << 1 }
        if paUrgent { flags |= 1 << 2 }
        if inTunnel { flags |= 1 << 3 }
        return flags
    }

    public var lineDisplayCode: String {
        switch lineCodeByte {
        case 1...10:
            return "C-\(lineCodeByte)"
        case 14:
            return "C-4a"
        case 24:
            return "C-4b"
        case 18:
            return "C-8a"
        case 28:
            return "C-8b"
        case 103:
            return "AVE"
        default:
            return "C-\(lineCodeByte)"
        }
    }

    public static func lineByte(for code: String) -> UInt8 {
        switch code.uppercased() {
        case "C-1", "C1": return 1
        case "C-2", "C2": return 2
        case "C-3", "C3": return 3
        case "C-4", "C4": return 4
        case "C-4A", "C4A": return 14
        case "C-4B", "C4B": return 24
        case "C-5", "C5": return 5
        case "C-7", "C7": return 7
        case "C-8", "C8": return 8
        case "C-8A", "C8A": return 18
        case "C-8B", "C8B": return 28
        case "C-9", "C9": return 9
        case "C-10", "C10": return 10
        case "AVE", "S-103": return 103
        default: return 0
        }
    }

    public func encode() -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        // Company ID little-endian (0xFFFF)
        bytes[0] = UInt8(TrenLinkBLE.manufacturerCompanyID & 0x00FF)
        bytes[1] = UInt8((TrenLinkBLE.manufacturerCompanyID >> 8) & 0x00FF)
        // Magic "TL"
        bytes[2] = TrenLinkBLE.magicBytes[0]
        bytes[3] = TrenLinkBLE.magicBytes[1]
        // Protocol version & kind
        bytes[4] = TrenLinkBLE.protocolVersion
        bytes[5] = kind.rawValue
        bytes[6] = lineCodeByte
        // trainNumber big-endian
        bytes[7] = UInt8((trainNumber >> 8) & 0x00FF)
        bytes[8] = UInt8(trainNumber & 0x00FF)
        bytes[9] = platformNumber
        // speedKmh big-endian
        bytes[10] = UInt8((speedKmh >> 8) & 0x00FF)
        bytes[11] = UInt8(speedKmh & 0x00FF)
        bytes[12] = flagsBitmask
        bytes[13] = carNumber
        // stationCodeShort big-endian
        bytes[14] = UInt8((stationCodeShort >> 8) & 0x00FF)
        bytes[15] = UInt8(stationCodeShort & 0x00FF)
        return Data(bytes)
    }

    public static func decode(_ data: Data) -> CompactBeaconAdvertisement? {
        guard data.count >= 16 else { return nil }
        let bytes = [UInt8](data)
        let companyID = UInt16(bytes[0]) | (UInt16(bytes[1]) << 8)
        guard companyID == TrenLinkBLE.manufacturerCompanyID else { return nil }
        guard bytes[2] == TrenLinkBLE.magicBytes[0],
              bytes[3] == TrenLinkBLE.magicBytes[1],
              bytes[4] == TrenLinkBLE.protocolVersion,
              let kind = CompactBeaconKind(rawValue: bytes[5]) else {
            return nil
        }

        let trainNumber = (UInt16(bytes[7]) << 8) | UInt16(bytes[8])
        let speedKmh = (UInt16(bytes[10]) << 8) | UInt16(bytes[11])
        let flags = bytes[12]
        let stationCodeShort = (UInt16(bytes[14]) << 8) | UInt16(bytes[15])

        return CompactBeaconAdvertisement(
            kind: kind,
            lineCodeByte: bytes[6],
            trainNumber: trainNumber,
            platformNumber: bytes[9],
            speedKmh: speedKmh,
            ltvActive: (flags & (1 << 0)) != 0,
            platformChanged: (flags & (1 << 1)) != 0,
            paUrgent: (flags & (1 << 2)) != 0,
            inTunnel: (flags & (1 << 3)) != 0,
            carNumber: bytes[13],
            stationCodeShort: stationCodeShort
        )
    }
}

public enum BLEChunkCodec {
    public static func split(payload: Data, maxChunkPayload: Int = 160) -> [Data] {
        guard !payload.isEmpty else { return [] }
        let chunkBodyLimit = max(1, maxChunkPayload)
        if payload.count <= chunkBodyLimit, payload.first == 0x7B {
            return [payload]
        }

        var chunks: [Data] = []
        let totalCount = Int(ceil(Double(payload.count) / Double(chunkBodyLimit)))
        let cappedTotal = min(totalCount, 255)
        var offset = 0
        var index: UInt8 = 0
        while offset < payload.count && Int(index) < cappedTotal {
            let end = min(offset + chunkBodyLimit, payload.count)
            var frame = Data([
                TrenLinkBLE.magicBytes[0],
                TrenLinkBLE.magicBytes[1],
                index,
                UInt8(cappedTotal)
            ])
            frame.append(payload.subdata(in: offset..<end))
            chunks.append(frame)
            offset = end
            index &+= 1
        }
        return chunks
    }
}

public struct BLEChunkAssembler: Sendable {
    private struct PartialMessage: Sendable {
        let total: Int
        var fragments: [Int: Data]
    }

    private var buffers: [String: PartialMessage] = [:]

    public init() {}

    public mutating func ingest(_ datagram: Data, forKey key: String) -> Data? {
        guard !datagram.isEmpty else { return nil }
        if datagram.first == 0x7B {
            buffers.removeValue(forKey: key)
            return datagram
        }

        guard datagram.count >= 5 else { return nil }
        let bytes = [UInt8](datagram)
        guard bytes[0] == TrenLinkBLE.magicBytes[0],
              bytes[1] == TrenLinkBLE.magicBytes[1] else {
            return nil
        }

        let index = Int(bytes[2])
        let total = Int(bytes[3])
        guard total > 0, index < total else { return nil }

        let body = datagram.subdata(in: 4..<datagram.count)
        if total == 1 {
            buffers.removeValue(forKey: key)
            return body
        }

        var current = buffers[key]
        if current == nil || current?.total != total {
            current = PartialMessage(total: total, fragments: [:])
        }
        current?.fragments[index] = body

        if let assembled = current, assembled.fragments.count == total {
            var output = Data()
            for idx in 0..<total {
                guard let part = assembled.fragments[idx] else {
                    buffers[key] = assembled
                    return nil
                }
                output.append(part)
            }
            buffers.removeValue(forKey: key)
            return output
        }

        buffers[key] = current
        return nil
    }

    public mutating func reset(key: String? = nil) {
        if let key {
            buffers.removeValue(forKey: key)
        } else {
            buffers.removeAll()
        }
    }
}
