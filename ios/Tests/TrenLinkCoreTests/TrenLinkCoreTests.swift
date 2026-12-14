import XCTest
@testable import TrenLinkCore

final class TrenLinkCoreTests: XCTestCase {
    func testPicoV2ZlibCompressedAndPlainRoundTripAndTamperRejection() {
        let sixLanguages: [String: String] = [
            "es": "Próxima parada, Córdoba.",
            "en": "Next stop, Córdoba.",
            "fr": "Prochain arrêt, Córdoba.",
            "ca": "Pròxima parada, Córdoba.",
            "eu": "Hurrengo geltokia, Córdoba.",
            "gl": "Próxima parada, Córdoba."
        ]

        // 1. Raw CoreBluetooth Manufacturer Data format (0xFF 0xFF + TL\x02\x04), TL6 + zlib
        let mfgFrames = PicoV2PAEncoder.encode(translations: sixLanguages, compress: true, includeCompanyID: true)
        XCTAssertGreaterThan(mfgFrames.count, 1)

        let assembler = PicoV2FragmentsAssembler()
        XCTAssertTrue(assembler.isPicoV2Frame(manufacturerData: mfgFrames[0]))

        var decoded: PicoDecodedNotice?
        for frame in mfgFrames.reversed() {
            if let notice = assembler.accept(manufacturerData: frame) {
                decoded = notice
            }
        }
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.text(for: .es), sixLanguages["es"])
        XCTAssertEqual(decoded?.text(for: .ca), sixLanguages["ca"])
        XCTAssertEqual(decoded?.text(for: .eu), sixLanguages["eu"])
        XCTAssertEqual(decoded?.text(for: .gl), sixLanguages["gl"])
        XCTAssertEqual(decoded?.text(for: .fr), sixLanguages["fr"])
        XCTAssertEqual(decoded?.text(for: .en), sixLanguages["en"])

        // 2. Android stripped format (without 0xFFFF prefix), plain text fallback
        let plainFrames = PicoV2PAEncoder.encode(rawText: "Aviso urgente en andén 4", compress: false, includeCompanyID: false)
        XCTAssertEqual(plainFrames.count, 2)
        var plainDecoded: PicoDecodedNotice?
        for frame in plainFrames {
            if let notice = assembler.accept(frame: frame) {
                plainDecoded = notice
            }
        }
        XCTAssertEqual(plainDecoded?.text(for: .es), "Aviso urgente en andén 4")

        // 3. Corrupted payload must fail CRC32 check
        var tamperedFrames = mfgFrames
        var lastBytes = [UInt8](tamperedFrames[tamperedFrames.count - 1])
        lastBytes[lastBytes.count - 1] ^= 0xFF
        tamperedFrames[tamperedFrames.count - 1] = Data(lastBytes)
        var tamperedResult: PicoDecodedNotice?
        for frame in tamperedFrames {
            if let notice = assembler.accept(manufacturerData: frame) {
                tamperedResult = notice
            }
        }
        XCTAssertNil(tamperedResult)

        // 4. Incomplete JSON missing any of the 6 required languages must be rejected
        XCTAssertNil(PicoV2PADecoder.decodeNotice(payload: #"{"es":"Hola","en":"Hi"}"#))
    }

    func testAVEEnRutaScheduleSpeedDelayAndStops() {
        XCTAssertEqual(AVEEnRutaData.clock(minute: 0), "07:20")
        XCTAssertEqual(AVEEnRutaData.clock(minute: 214), "10:54")
        XCTAssertEqual(AVEEnRutaData.stops.count, 6)

        let start = AVEProgress(minute: 0, delay: 0)
        XCTAssertEqual(start.nextStop?.name, "Córdoba")
        XCTAssertEqual(start.speedKmh, 0)

        let mid = AVEProgress(minute: 50, delay: 0)
        XCTAssertGreaterThan(mid.speedKmh, 200)
        let delayedMid = mid.toggleDelay()
        XCTAssertEqual(delayedMid.delay, 8)
        XCTAssertEqual(delayedMid.minute, 58)
        XCTAssertEqual(delayedMid.timeAt(AVEEnRutaData.stops.last!), "11:02")

        let finished = AVEProgress(minute: 214, delay: 0)
        XCTAssertNil(finished.nextStop)
        XCTAssertEqual(finished.speedKmh, 0)
    }
}
