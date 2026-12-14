import XCTest
@testable import TrenLinkCore

final class TrenLinkCoreTests: XCTestCase {
    func testPicoV2ZlibCompressedAndPlainRoundTripAndTamperRejection() {
        let threeLanguages: [String: String] = [
            "es": "Próxima parada, Córdoba.",
            "gl": "Próxima parada, Córdoba.",
            "ja": "次の停車駅はコルドバです。"
        ]

        // 1. Raw CoreBluetooth Manufacturer Data format (0xFF 0xFF + TL\x02\x04), TL6 + zlib
        let mfgFrames = PicoV2PAEncoder.encode(translations: threeLanguages, compress: true, includeCompanyID: true)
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
        XCTAssertEqual(decoded?.text(for: .es), threeLanguages["es"])
        XCTAssertEqual(decoded?.text(for: .gl), threeLanguages["gl"])
        XCTAssertEqual(decoded?.text(for: .ja), threeLanguages["ja"])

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
        XCTAssertEqual(plainDecoded?.text(for: .ja), "Aviso urgente en andén 4")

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

        // 4. Resilient decode falls back to Spanish when optional languages are omitted, and rejects blank "es"
        let fallbackOnlyEs = PicoV2PADecoder.decodeNotice(payload: #"{"es":"Aviso en estación"}"#)
        XCTAssertEqual(fallbackOnlyEs?["es"], "Aviso en estación")
        XCTAssertEqual(fallbackOnlyEs?["gl"], "Aviso en estación")
        XCTAssertEqual(fallbackOnlyEs?["ja"], "Aviso en estación")
        XCTAssertNil(PicoV2PADecoder.decodeNotice(payload: #"{"es":"   ","ja":"お知らせ"}"#))
    }

    func testTrainStatusCRC16RoundTripAndTamperRejection() {
        for state in TrainState.allCases {
            let status = TrainStatus(
                seq: 42 + Int(state.rawValue),
                state: state,
                speedKmh: state.defaultSpeedKmh,
                delayMinutes: state == .retrasado ? 8 : 0,
                flags: TrainStatus.flagTSR | TrainStatus.flagTunnel | TrainStatus.flagDoorsOpen,
                nextStopIndex: 2
            )

            let mfgData = PicoV2TrainStatusCodec.encode(status, includeCompanyID: true)
            XCTAssertEqual(mfgData.count, PicoV2Constants.trainStatusFrameLength + 2)
            XCTAssertEqual(PicoV2TrainStatusCodec.decode(manufacturerData: mfgData), status)

            let rawFrame = PicoV2TrainStatusCodec.encode(status, includeCompanyID: false)
            XCTAssertEqual(rawFrame.count, PicoV2Constants.trainStatusFrameLength)
            let decodedRaw = PicoV2TrainStatusCodec.decode(manufacturerData: rawFrame)
            XCTAssertEqual(decodedRaw, status)
            XCTAssertTrue(decodedRaw?.hasSpeedRestriction == true)
            XCTAssertTrue(decodedRaw?.inTunnel == true)
            XCTAssertTrue(decodedRaw?.doorsOpen == true)

            var tampered = [UInt8](rawFrame)
            tampered[8] ^= 0x01
            XCTAssertNil(PicoV2TrainStatusCodec.decode(manufacturerData: Data(tampered)))

            XCTAssertTrue(PicoV2PacketDetector.isTrenLinkV2(manufacturerData: mfgData))
            XCTAssertTrue(PicoV2PacketDetector.isTrenLinkV2(manufacturerData: rawFrame))
        }

        let paFrames = PicoV2PAEncoder.encode(rawText: "Hola", compress: false, includeCompanyID: true)
        XCTAssertTrue(PicoV2PacketDetector.isTrenLinkV2(manufacturerData: paFrames[0]))
        XCTAssertFalse(PicoV2PacketDetector.isTrenLinkV2(manufacturerData: Data([0xFF, 0xFF, 0x00, 0x00, 0x00, 0x00])))
    }

    func testPAAnnouncementSyncParser() {
        let delayed = PAAnnouncementSyncParser.parseSpanishNotice("Retraso de 12 minutos por incidencia en vía")
        XCTAssertEqual(delayed.delayOverride, 12)
        XCTAssertFalse(delayed.stoppedByConductor)

        let stopped = PAAnnouncementSyncParser.parseSpanishNotice("El tren permanece parado por avería técnica")
        XCTAssertTrue(stopped.stoppedByConductor)

        let resumed = PAAnnouncementSyncParser.parseSpanishNotice("Reanudamos la marcha sin retraso")
        XCTAssertTrue(resumed.resumed)
        XCTAssertTrue(resumed.clearDelay)
    }

    func testAVEEnRutaScheduleSpeedDelayAndStops() {
        var utcCalendar = Calendar(identifier: .gregorian)
        utcCalendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let ref1600 = utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 16, minute: 0))!
        let ref2230 = utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 22, minute: 30))!

        XCTAssertEqual(AVEEnRutaData.clock(offsetMinutes: 0, from: ref1600, calendar: utcCalendar), "16:00")
        XCTAssertEqual(AVEEnRutaData.clock(offsetMinutes: 214, from: ref1600, calendar: utcCalendar), "19:34")
        XCTAssertEqual(AVEEnRutaData.clock(offsetMinutes: 214, from: ref2230, calendar: utcCalendar), "02:04")
        XCTAssertEqual(AVEEnRutaData.stops.count, 6)

        let start = AVEProgress(minute: 0, delay: 0)
        XCTAssertEqual(start.nextStop?.name, "Córdoba")
        XCTAssertEqual(start.speedKmh, 0)
        XCTAssertEqual(start.timeAt(AVEEnRutaData.stops[0], relativeTo: ref1600, calendar: utcCalendar), "16:00")
        XCTAssertEqual(start.timeAt(AVEEnRutaData.stops[1], relativeTo: ref1600, calendar: utcCalendar), "17:45")
        XCTAssertEqual(start.timeAt(AVEEnRutaData.stops[5], relativeTo: ref1600, calendar: utcCalendar), "19:34")

        let mid = AVEProgress(minute: 50, delay: 0)
        XCTAssertGreaterThan(mid.speedKmh, 200)
        let delayedMid = mid.toggleDelay()
        XCTAssertEqual(delayedMid.delay, 8)
        XCTAssertEqual(delayedMid.minute, 58)

        let delayedAtLeg2 = AVEProgress(minute: 127, delay: 8)
        XCTAssertEqual(delayedAtLeg2.minutesToNext, 14)
        XCTAssertEqual(delayedAtLeg2.minutesRemaining, 95)
        XCTAssertEqual(delayedAtLeg2.timeAt(AVEEnRutaData.stops[0], relativeTo: ref1600, calendar: utcCalendar), "13:53")
        XCTAssertEqual(delayedAtLeg2.timeAt(AVEEnRutaData.stops[2], relativeTo: ref1600, calendar: utcCalendar), "16:14")
        XCTAssertEqual(delayedAtLeg2.timeAt(AVEEnRutaData.stops[5], relativeTo: ref1600, calendar: utcCalendar), "17:35")

        let overridden = AVEProgress(minute: 50, delay: 8, liveSpeedOverrideKmh: 165)
        XCTAssertEqual(overridden.speedKmh, 165)

        let finished = AVEProgress(minute: 214, delay: 0)
        XCTAssertNil(finished.nextStop)
        XCTAssertEqual(finished.speedKmh, 0)

        XCTAssertEqual(AVEEnRutaData.minuteForNextStopIndex(0, delay: 0), 0)
        XCTAssertEqual(AVEEnRutaData.minuteForNextStopIndex(1, delay: 0), 52)
        XCTAssertEqual(AVEEnRutaData.minuteForNextStopIndex(2, delay: 8), 127)
        XCTAssertNil(AVEEnRutaData.minuteForNextStopIndex(255, delay: 0))
    }

    func testAppStringsAreLocalizedAcrossAllThreeLanguages() {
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
            XCTAssertFalse(s.trainStatusAlertTitle.isEmpty)

            XCTAssertFalse(s.liveActivityHeaderSubtitle.contains("AVE"))
            XCTAssertFalse(s.liveActivityHeaderSubtitle.localizedCaseInsensitiveContains("demo"))
            XCTAssertFalse(s.liveActivityHeaderSubtitle.contains("デモ"))
            XCTAssertFalse(s.notificationDefaultSubtitle.localizedCaseInsensitiveContains("demo"))
            XCTAssertFalse(s.notificationDefaultSubtitle.contains("デモ"))
            XCTAssertFalse(s.tripFinished.localizedCaseInsensitiveContains("simul"))

            for state in TrainState.allCases {
                XCTAssertFalse(s.trainStateLabel(state).isEmpty)
                XCTAssertFalse(s.liveStatusHeader(state: state).isEmpty)
            }

            let noFlags = TrainStatus(seq: 1, state: .enMarcha, speedKmh: 250, flags: 0)
            XCTAssertNil(s.trainStatusFlags(noFlags))
            let withTsr = TrainStatus(seq: 2, state: .retrasado, speedKmh: 160, flags: TrainStatus.flagTSR)
            XCTAssertEqual(s.trainStatusFlags(withTsr), s.flagTsrShort)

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
    }
}
