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

    func testCercaniasRoutesLoadingOccupancyPMRAndObras() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let routesURL = packageRoot.appendingPathComponent("TrenLink/Resources/routes.json")
        let routesData = try Data(contentsOf: routesURL)
        let routes = try CercaniasRouteLoader.decode(from: routesData)

        XCTAssertEqual(routes.count, 21)
        XCTAssertEqual(routes.filter { $0.stops.first == "Chamartín" }.count, 11)
        XCTAssertEqual(routes.filter { $0.stops.first == "Atocha" }.count, 10)

        let pkt = CercaniasPacket(train: "27345", occupancy: [82, 63, 91, 48, 22, 36])
        XCTAssertEqual(pkt.best(pmr: false), 5)
        XCTAssertEqual(pkt.best(pmr: true), 5)

        let pkt2 = CercaniasPacket(train: "27345", occupancy: [64, 27, 83, 44, 72, 41])
        XCTAssertEqual(pkt2.best(pmr: false), 2)
        let pkt3 = CercaniasPacket(train: "27345", occupancy: [43, 52, 80, 18, 35, 60])
        XCTAssertEqual(pkt3.best(pmr: false), 4)
        XCTAssertEqual(pkt3.best(pmr: true), 5)

        XCTAssertEqual(CercaniasEngine.directionText(from: 3, to: 3), "Estás en el coche recomendado")
        XCTAssertEqual(CercaniasEngine.directionText(from: 3, to: 2), "1 coche hacia la cabeza del tren")
        XCTAssertEqual(CercaniasEngine.directionText(from: 3, to: 5), "2 coches hacia la cola del tren")

        let c4 = try XCTUnwrap(routes.first { $0.line == "C-4a" })
        XCTAssertTrue(CercaniasEngine.isLimit(tick: 25))
        XCTAssertEqual(CercaniasEngine.speed(route: c4, tick: 25), 25)
        XCTAssertEqual(CercaniasEngine.delayMinutes(tick: 25), 5)
        XCTAssertEqual(CercaniasEngine.speed(route: c4, tick: c4.end), 0)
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
