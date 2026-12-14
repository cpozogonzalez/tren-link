import XCTest
@testable import TrenLinkCore

final class TrenLinkCoreTests: XCTestCase {
    func testCompactBeaconAdvertisementRoundTripPlatformAndAVE() {
        let platformAdv = CompactBeaconAdvertisement(
            kind: .platform,
            lineCodeByte: CompactBeaconAdvertisement.lineByte(for: "C-4a"),
            trainNumber: 27252,
            platformNumber: 4,
            speedKmh: 0,
            ltvActive: false,
            platformChanged: true,
            paUrgent: false,
            inTunnel: false,
            carNumber: 0,
            stationCodeShort: 18000
        )

        let encoded = platformAdv.encode()
        XCTAssertEqual(encoded.count, 16)

        let decoded = CompactBeaconAdvertisement.decode(encoded)
        XCTAssertEqual(decoded, platformAdv)
        XCTAssertEqual(decoded?.lineDisplayCode, "C-4a")
        XCTAssertEqual(decoded?.platformChanged, true)
        XCTAssertEqual(decoded?.stationCodeShort, 18000)

        let aveAdv = CompactBeaconAdvertisement(
            kind: .trainLargaDistancia,
            lineCodeByte: CompactBeaconAdvertisement.lineByte(for: "AVE"),
            trainNumber: 3102,
            platformNumber: 0,
            speedKmh: 162,
            ltvActive: true,
            platformChanged: false,
            paUrgent: true,
            inTunnel: true,
            carNumber: 4,
            stationCodeShort: 17000
        )

        let decodedAVE = CompactBeaconAdvertisement.decode(aveAdv.encode())
        XCTAssertEqual(decodedAVE, aveAdv)
        XCTAssertEqual(decodedAVE?.lineDisplayCode, "AVE")
        XCTAssertEqual(decodedAVE?.speedKmh, 162)
        XCTAssertEqual(decodedAVE?.ltvActive, true)
        XCTAssertEqual(decodedAVE?.inTunnel, true)
        XCTAssertEqual(decodedAVE?.carNumber, 4)
    }

    func testCompactBeaconRejectsInvalidPayloads() {
        XCTAssertNil(CompactBeaconAdvertisement.decode(Data([0xFF, 0xFF, 0x54])))
        var wrongMagic = CompactBeaconAdvertisement(
            kind: .platform,
            lineCodeByte: 4,
            trainNumber: 123,
            platformNumber: 1,
            speedKmh: 0,
            ltvActive: false,
            platformChanged: false,
            paUrgent: false,
            inTunnel: false,
            carNumber: 0,
            stationCodeShort: 18000
        ).encode()
        wrongMagic[2] = 0x00
        XCTAssertNil(CompactBeaconAdvertisement.decode(wrongMagic))
    }

    func testBLEChunkCodecAndAssemblerSingleAndMultiChunkOutOfOrder() throws {
        let small = Data("{\"ok\":true}".utf8)
        let smallChunks = BLEChunkCodec.split(payload: small, maxChunkPayload: 150)
        XCTAssertEqual(smallChunks, [small])

        var assembler = BLEChunkAssembler()
        XCTAssertEqual(assembler.ingest(smallChunks[0], forKey: "test"), small)

        let largePA = DemoScenarios.trackChangePA(now: 1_700_000_000)
        let encodedLarge = try JSONEncoder().encode(largePA)
        XCTAssertGreaterThan(encodedLarge.count, 500)

        let chunks = BLEChunkCodec.split(payload: encodedLarge, maxChunkPayload: 150)
        XCTAssertGreaterThan(chunks.count, 3)

        // Feed in reverse order to validate reassembly independent of packet arrival order
        var assembled: Data?
        for chunk in chunks.reversed() {
            assembled = assembler.ingest(chunk, forKey: "pa")
        }
        XCTAssertEqual(assembled, encodedLarge)

        let decodedPA = try JSONDecoder().decode(PAAnnouncement.self, from: try XCTUnwrap(assembled))
        XCTAssertEqual(decodedPA, largePA)
    }

    func testRenfeLabelParserRealFormats() {
        let p1 = RenfeLabelParser.parse("C2-75512-PLATF.(3)")
        XCTAssertEqual(p1.lineCode, "C-2")
        XCTAssertEqual(p1.trainNumber, "75512")
        XCTAssertEqual(p1.platform, 3)

        let p2 = RenfeLabelParser.parse("C4a-27252-PLATF.(2)")
        XCTAssertEqual(p2.lineCode, "C-4a")
        XCTAssertEqual(p2.trainNumber, "27252")
        XCTAssertEqual(p2.platform, 2)

        let p3 = RenfeLabelParser.parse("C5-27933")
        XCTAssertEqual(p3.lineCode, "C-5")
        XCTAssertEqual(p3.trainNumber, "27933")
        XCTAssertNil(p3.platform)
    }

    func testGTFSRTVehiclePositionsAndAlertsDecoding() throws {
        let vpJSON = """
        {
          "header": {"gtfsRealtimeVersion": "2.0", "timestamp": "1797074582"},
          "entity": [{
            "id": "VP_C4a-27252",
            "vehicle": {
              "trip": {"tripId": "1045S27252C4a"},
              "position": {"latitude": 40.40667, "longitude": -3.6894},
              "currentStatus": "STOPPED_AT",
              "timestamp": "1797074577",
              "stopId": "18000",
              "vehicle": {"id": "27252", "label": "C4a-27252-PLATF.(4)"}
            }
          }]
        }
        """
        let vpFeed = try JSONDecoder().decode(GTFSVehiclePositionsFeed.self, from: Data(vpJSON.utf8))
        let entity = try XCTUnwrap(vpFeed.entity?.first)
        XCTAssertEqual(entity.vehicle?.stopId, "18000")
        XCTAssertTrue(RenfeLabelParser.isMadridCoordinate(
            latitude: try XCTUnwrap(entity.vehicle?.position?.latitude),
            longitude: try XCTUnwrap(entity.vehicle?.position?.longitude)
        ))

        let alertsJSON = """
        {
          "header": {"gtfsRealtimeVersion": "2.0", "timestamp": "1797074584"},
          "entity": [{
            "id": "AVISO_532205",
            "alert": {
              "informedEntity": [{"stopId": "18000"}],
              "descriptionText": {
                "translation": [{"text": "ASC 01, VIA 1 SENTIDO ATOCHA", "language": "es"}]
              }
            }
          }]
        }
        """
        let alertsFeed = try JSONDecoder().decode(GTFSAlertsFeed.self, from: Data(alertsJSON.utf8))
        XCTAssertEqual(alertsFeed.entity?.first?.alert?.informedEntity?.first?.stopId, "18000")
        XCTAssertEqual(alertsFeed.entity?.first?.alert?.descriptionText?.translation?.first?.text, "ASC 01, VIA 1 SENTIDO ATOCHA")
    }

    func testPlatformMatcherScenarios() {
        let expected = MadridCatalog.defaultDepartures(for: "18000", mode: .cercanias).first { $0.lineCode == "C-4a" }
        XCTAssertNotNil(expected)

        let confirmedResult = PlatformMatcher.evaluate(expected: expected, beacon: DemoScenarios.atochaConfirmed())
        if case let .confirmed(line, number, _, platform, _) = confirmedResult {
            XCTAssertEqual(line, "C-4a")
            XCTAssertEqual(number, "27252")
            XCTAssertEqual(platform, 4)
        } else {
            XCTFail("Expected confirmed match")
        }

        let trackChangeResult = PlatformMatcher.evaluate(expected: expected, beacon: DemoScenarios.atochaTrackChange())
        if case let .wrongTrainTrackChange(incomingLine, _, incomingPlatform, expectedLine, _, newPlatform, _) = trackChangeResult {
            XCTAssertEqual(incomingLine, "C-3")
            XCTAssertEqual(incomingPlatform, 4)
            XCTAssertEqual(expectedLine, "C-4a")
            XCTAssertEqual(newPlatform, 6)
        } else {
            XCTFail("Expected wrongTrainTrackChange match")
        }

        let otherBeacon = PlatformBeaconPayload(
            beaconId: "B1",
            stationId: "18000",
            stationName: "Atocha",
            platform: 2,
            incomingTrainNumber: "19850",
            incomingLineCode: "C-1",
            incomingDestination: "Aeropuerto T4",
            arrivalSeconds: 30,
            isTrainAtPlatform: false
        )
        let wrongResult = PlatformMatcher.evaluate(expected: expected, beacon: otherBeacon)
        if case let .wrongTrain(incomingLine, _, _, expectedLine, _) = wrongResult {
            XCTAssertEqual(incomingLine, "C-1")
            XCTAssertEqual(expectedLine, "C-4a")
        } else {
            XCTFail("Expected wrongTrain match")
        }

        let infoResult = PlatformMatcher.evaluate(expected: nil, beacon: DemoScenarios.atochaConfirmed())
        if case let .informational(incomingLine, _, platform, _) = infoResult {
            XCTAssertEqual(incomingLine, "C-4a")
            XCTAssertEqual(platform, 4)
        } else {
            XCTFail("Expected informational match")
        }
    }

    func testPATranslationsAndFallback() {
        let pa = DemoScenarios.trackChangePA()
        XCTAssertEqual(pa.text(for: .es), pa.textEs)
        XCTAssertTrue(pa.text(for: .en).contains("Platform 6"))
        XCTAssertTrue(pa.text(for: .fr).contains("voie 6"))
        XCTAssertTrue(pa.text(for: .de).contains("Gleis 6"))
        XCTAssertTrue(pa.text(for: .ar).contains("6"))
        XCTAssertTrue(pa.text(for: .zh).contains("6"))
        XCTAssertTrue(pa.text(for: .uk).contains("6"))
    }

    func testRemoteControlEventChunkedRoundTrip() throws {
        let event = DemoScenarios.controlAtochaTrackChange(now: 1_700_000_123)
        let data = try JSONEncoder().encode(event)
        let chunks = BLEChunkCodec.split(payload: data, maxChunkPayload: 150)
        XCTAssertGreaterThan(chunks.count, 1)

        var assembler = BLEChunkAssembler()
        var reassembled: Data?
        for chunk in chunks {
            reassembled = assembler.ingest(chunk, forKey: TrenLinkBLE.controlCharacteristicUUID)
        }
        let decoded = try JSONDecoder().decode(RemoteControlEvent.self, from: try XCTUnwrap(reassembled))
        XCTAssertEqual(decoded, event)
        XCTAssertEqual(decoded.accentStyle, "red")
        XCTAssertEqual(decoded.compactRightText, "TRK 6!")
    }

    func testAlwaysOnDetectorAndNotificationDecision() {
        XCTAssertFalse(DeviceAlwaysOnDetector.supportsAlwaysOnDisplay(machineIdentifier: "iPhone15,4"))
        XCTAssertFalse(DeviceAlwaysOnDetector.supportsAlwaysOnDisplay(machineIdentifier: "iPhone17,3"))
        XCTAssertFalse(DeviceAlwaysOnDetector.supportsAlwaysOnDisplay(machineIdentifier: "arm64"))
        XCTAssertTrue(DeviceAlwaysOnDetector.supportsAlwaysOnDisplay(machineIdentifier: "iPhone15,2"))
        XCTAssertTrue(DeviceAlwaysOnDetector.supportsAlwaysOnDisplay(machineIdentifier: "iPhone16,1"))
        XCTAssertTrue(DeviceAlwaysOnDetector.supportsAlwaysOnDisplay(machineIdentifier: "iPhone17,1"))
        XCTAssertTrue(DeviceAlwaysOnDetector.supportsAlwaysOnDisplay(machineIdentifier: "iPhone18,1"))

        var smartEvent = DemoScenarios.controlAtochaTrackChange()
        smartEvent.notificationPolicy = "smart"
        XCTAssertTrue(smartEvent.sendNotification)

        // AOD + Live Activity active -> skip duplicate notification
        XCTAssertFalse(NotificationDecision.shouldPostNotification(event: smartEvent, hasAlwaysOnDisplay: true, isLiveActivityActive: true))
        // AOD + Live Activity inactive -> notify so user doesn't miss it
        XCTAssertTrue(NotificationDecision.shouldPostNotification(event: smartEvent, hasAlwaysOnDisplay: true, isLiveActivityActive: false))
        // No AOD + Live Activity active -> notify to wake lock screen
        XCTAssertTrue(NotificationDecision.shouldPostNotification(event: smartEvent, hasAlwaysOnDisplay: false, isLiveActivityActive: true))

        // Explicit overrides
        smartEvent.notificationPolicy = "always"
        XCTAssertTrue(NotificationDecision.shouldPostNotification(event: smartEvent, hasAlwaysOnDisplay: true, isLiveActivityActive: true))
        smartEvent.notificationPolicy = "never"
        XCTAssertFalse(NotificationDecision.shouldPostNotification(event: smartEvent, hasAlwaysOnDisplay: false, isLiveActivityActive: false))
    }

    func testPicoV2ZlibCompressedAndPlainRoundTripAndTamperRejection() {
        let sixLanguages: [String: String] = [
            "es": "Próxima parada, Atocha Cercanías.",
            "en": "Next stop, Atocha Cercanías.",
            "fr": "Prochain arrêt, Atocha Cercanías.",
            "ca": "Pròxima parada, Atocha Cercanías.",
            "eu": "Hurrengo geltokia, Atocha Cercanías.",
            "gl": "Próxima parada, Atocha Cercanías."
        ]

        // 1. iOS CoreBluetooth format (with 0xFF 0xFF company ID prefix), compressed TL6 + zlib
        let mfgFrames = PicoV2PAEncoder.encode(translations: sixLanguages, compress: true, includeCompanyID: true)
        XCTAssertGreaterThan(mfgFrames.count, 1)

        let assembler = PicoV2FragmentsAssembler()
        XCTAssertTrue(assembler.isPicoV2Frame(manufacturerData: mfgFrames[0]))

        // Out-of-order reassembly
        var decoded: PicoDecodedNotice?
        for frame in mfgFrames.reversed() {
            if let notice = assembler.accept(manufacturerData: frame) {
                decoded = notice
            }
        }
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.translations["es"], sixLanguages["es"])
        XCTAssertEqual(decoded?.translations["ca"], sixLanguages["ca"])
        XCTAssertEqual(decoded?.translations["eu"], sixLanguages["eu"])
        XCTAssertEqual(decoded?.translations["gl"], sixLanguages["gl"])
        XCTAssertEqual(decoded?.text(for: .en), sixLanguages["en"])

        // 2. Android stripped format (without 0xFFFF prefix), uncompressed plain text fallback
        let plainFrames = PicoV2PAEncoder.encode(rawText: "Aviso urgente en andén 4", compress: false, includeCompanyID: false)
        XCTAssertEqual(plainFrames.count, 2)
        var plainDecoded: PicoDecodedNotice?
        for frame in plainFrames {
            if let notice = assembler.accept(frame: frame) {
                plainDecoded = notice
            }
        }
        XCTAssertEqual(plainDecoded?.translations["es"], "Aviso urgente en andén 4")

        // 3. Tampered payload byte must fail CRC32 check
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

        // 4. Incomplete JSON missing one of the 6 required languages must be rejected
        XCTAssertNil(PicoV2PADecoder.decodeNotice(payload: #"{"es":"Hola","en":"Hi"}"#))
    }

    func testCercaniasRoutesLoadingOccupancyPMRAndObras() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // TrenLinkCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // ios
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
        XCTAssertEqual(pkt3.best(pmr: true), 5) // PMR only considers cars 2 and 5

        XCTAssertEqual(CercaniasEngine.directionText(from: 3, to: 3), "Estás en el coche recomendado")
        XCTAssertEqual(CercaniasEngine.directionText(from: 3, to: 2), "1 coche hacia la cabeza del tren")
        XCTAssertEqual(CercaniasEngine.directionText(from: 3, to: 5), "2 coches hacia la cola del tren")

        let c4 = routes.first { $0.line == "C-4a" }!
        XCTAssertTrue(CercaniasEngine.isLimit(tick: 25))
        XCTAssertEqual(CercaniasEngine.speed(route: c4, tick: 25), 25)
        XCTAssertEqual(CercaniasEngine.delayMinutes(tick: 25), 5)
        XCTAssertEqual(CercaniasEngine.speed(route: c4, tick: c4.end), 0)
    }

    func testAVEEnRutaScheduleSpeedDelayAndNearestToilet() {
        XCTAssertEqual(AVEEnRutaData.clock(minute: 0), "07:20")
        XCTAssertEqual(AVEEnRutaData.clock(minute: 214), "10:54")
        XCTAssertEqual(AVEEnRutaData.stops.count, 6)
        XCTAssertEqual(AVEEnRutaData.toilets.count, 11)

        let start = AVEProgress(minute: 0, delay: 0)
        XCTAssertEqual(start.nextStop?.name, "Córdoba")
        XCTAssertEqual(start.speedKmh, 0)

        let mid = AVEProgress(minute: 50, delay: 0)
        XCTAssertGreaterThan(mid.speedKmh, 200)
        let delayedMid = mid.toggleDelay()
        XCTAssertEqual(delayedMid.delay, 8)
        XCTAssertEqual(delayedMid.minute, 58)
        XCTAssertEqual(delayedMid.timeAt(AVEEnRutaData.stops.last!), "11:02")

        let closestAtMid = AVEEnRutaData.nearestAvailableToilet(for: mid)
        XCTAssertNotNil(closestAtMid)
        XCTAssertEqual(closestAtMid?.status(for: mid), .available)

        let finished = AVEProgress(minute: 214, delay: 0)
        XCTAssertNil(finished.nextStop)
        XCTAssertEqual(finished.speedKmh, 0)
        XCTAssertNil(AVEEnRutaData.nearestAvailableToilet(for: finished))
    }
}
