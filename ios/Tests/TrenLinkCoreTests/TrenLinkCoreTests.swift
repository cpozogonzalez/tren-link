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

    func testSimulationCatalogEncodesAndDecodesAllScenariosInSixLanguages() {
        XCTAssertEqual(AVESimulationCatalog.scenarios.count, 6)
        XCTAssertEqual(AVESimulationCatalog.guidedStory.count, 4)

        for scenario in AVESimulationCatalog.scenarios {
            let progress = AVEProgress(minute: scenario.minute, delay: scenario.delay)
            XCTAssertNotNil(progress.nextStop, "Scenario \(scenario.id) must keep Live Activity active")

            let framesA = AVESimulationCatalog.encodeSimulatedPicoFrames(for: scenario, nonce: 1001)
            let framesB = AVESimulationCatalog.encodeSimulatedPicoFrames(for: scenario, nonce: 1002)
            XCTAssertGreaterThan(framesA.count, 1)
            XCTAssertGreaterThan(framesB.count, 1)

            let noticeA = AVESimulationCatalog.decodeSimulatedPicoFrames(framesA)
            let noticeB = AVESimulationCatalog.decodeSimulatedPicoFrames(framesB)
            XCTAssertNotNil(noticeA)
            XCTAssertNotNil(noticeB)
            XCTAssertNotEqual(noticeA?.id, noticeB?.id, "Distinct nonces must produce distinct CRC32 IDs")

            for language in PALanguage.allCases {
                XCTAssertEqual(noticeA?.text(for: language), scenario.text(for: language))
                XCTAssertFalse((noticeA?.text(for: language) ?? "").isEmpty)
            }
        }
    }

    func testAppStringsAndScenariosAreLocalizedAcrossAllSixLanguages() {
        let spanishSummary = PALanguage.es.strings.liveActivitySummary(
            minutesToNext: 9,
            stopName: "Córdoba",
            arrivalTime: "10:54"
        )

        var seenSummaries: Set<String> = [spanishSummary]
        for language in PALanguage.allCases {
            let s = language.strings
            XCTAssertFalse(s.ticketTitle.isEmpty)
            XCTAssertFalse(s.routeTitle.isEmpty)
            XCTAssertFalse(s.zoomToTrain.isEmpty)
            XCTAssertFalse(s.liveActivityHeaderSubtitle.isEmpty)
            XCTAssertFalse(s.notificationTitle(language: language).isEmpty)
            XCTAssertFalse(s.simulationsNavTitle.isEmpty)

            let summary = s.liveActivitySummary(
                minutesToNext: 9,
                stopName: "Córdoba",
                arrivalTime: "10:54"
            )
            XCTAssertFalse(summary.isEmpty)
            if language != .es {
                XCTAssertNotEqual(summary, spanishSummary, "\(language.rawValue) Live Activity summary must differ from es")
            }
            seenSummaries.insert(summary)
        }
        XCTAssertEqual(seenSummaries.count, PALanguage.allCases.count)

        for scenario in AVESimulationCatalog.scenarios {
            for language in PALanguage.allCases {
                XCTAssertFalse(scenario.title(for: language).isEmpty)
                XCTAssertFalse(scenario.subtitle(for: language).isEmpty)
                XCTAssertFalse(scenario.category.title(for: language).isEmpty)
                XCTAssertFalse(scenario.text(for: language).isEmpty)
            }
        }
    }
}
