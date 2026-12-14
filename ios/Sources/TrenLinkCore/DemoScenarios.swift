import Foundation

public enum DemoScenarios {
    public static func atochaConfirmed(now: TimeInterval = Date().timeIntervalSince1970) -> PlatformBeaconPayload {
        PlatformBeaconPayload(
            beaconId: "BLE-ATO-VIA4-01",
            stationId: "18000",
            stationName: "Madrid-Atocha Cercanías",
            platform: 4,
            incomingTrainNumber: "27252",
            incomingLineCode: "C-4a",
            incomingDestination: "Alcobendas-S.S. Reyes",
            arrivalSeconds: 25,
            isTrainAtPlatform: false,
            reassignedFromPlatform: nil,
            reassignedReason: nil,
            expectedTrainRedirectPlatform: nil,
            expectedTrainLineCode: "C-4a",
            timestamp: now
        )
    }

    public static func atochaTrackChange(now: TimeInterval = Date().timeIntervalSince1970) -> PlatformBeaconPayload {
        PlatformBeaconPayload(
            beaconId: "BLE-ATO-VIA4-02",
            stationId: "18000",
            stationName: "Madrid-Atocha Cercanías",
            platform: 4,
            incomingTrainNumber: "23104",
            incomingLineCode: "C-3",
            incomingDestination: "Aranjuez",
            arrivalSeconds: 15,
            isTrainAtPlatform: true,
            reassignedFromPlatform: 3,
            reassignedReason: "Delayed C-3 train (+7 min) is occupying Platform 4. Your C-4a to Alcobendas has been reassigned to Platform 6.",
            expectedTrainRedirectPlatform: 6,
            expectedTrainLineCode: "C-4a",
            timestamp: now
        )
    }

    public static func solTunnelLTV(now: TimeInterval = Date().timeIntervalSince1970) -> OnboardTelemetryPayload {
        OnboardTelemetryPayload(
            beaconId: "BLE-TRAIN-465-27252-C3",
            serviceMode: .cercanias,
            trainSeries: "465 Civia · 5 cars",
            trainNumber: "27252",
            lineCode: "C-4a",
            origin: "Parla",
            destination: "Alcobendas-S.S. Reyes",
            detectedCarNumber: 3,
            speedKmh: 42,
            maxSpeedKmh: 100,
            inTunnel: true,
            ltv: LTVInfo(
                isActive: true,
                limitKmh: 45,
                normalKmh: 90,
                segmentName: "Sol Tunnel · KP 2+400 – KP 4+100",
                reason: "Adif Temporary Speed Restriction (TSR) due to track maintenance and expansion joint works.",
                estimatedDelayMinutes: 4,
                adifCode: "LTV-MAD-042"
            ),
            nextStopName: "Nuevos Ministerios",
            nextStopEtaMinutes: 4,
            distanceToNextStopKm: 2.6,
            delayMinutes: 4,
            stops: [
                UpcomingStop(stationId: "18000", stationName: "Madrid-Atocha Cercanías", etaMinutes: 0, scheduledTime: "12:18", isPassed: true, connections: ["C-1", "C-2", "C-5", "C-7", "C-10", "AVE"]),
                UpcomingStop(stationId: "18101", stationName: "Sol", etaMinutes: 0, scheduledTime: "12:22", isCurrent: true, platform: 1, connections: ["C-3", "Metro"]),
                UpcomingStop(stationId: "18002", stationName: "Nuevos Ministerios", etaMinutes: 4, scheduledTime: "12:26", isNext: true, platform: 2, connections: ["C-1", "C-2", "C-7", "C-8", "C-10"]),
                UpcomingStop(stationId: "17000", stationName: "Madrid-Chamartín", etaMinutes: 9, scheduledTime: "12:31", platform: 6, connections: ["C-1", "C-2", "C-7", "C-8", "AVE"]),
                UpcomingStop(stationId: "19003", stationName: "Alcobendas-S.S. Reyes", etaMinutes: 24, scheduledTime: "12:46", platform: 1, connections: [])
            ],
            cars: [
                CarOccupancy(carNumber: 1, occupancyPercent: 86, level: .high, hasPMR: false, hasBikes: true, toiletState: .none),
                CarOccupancy(carNumber: 2, occupancyPercent: 72, level: .high, hasPMR: false, hasBikes: false, toiletState: .none),
                CarOccupancy(carNumber: 3, occupancyPercent: 44, level: .medium, hasPMR: true, hasBikes: false, toiletState: .available),
                CarOccupancy(carNumber: 4, occupancyPercent: 31, level: .low, hasPMR: false, hasBikes: false, toiletState: .none),
                CarOccupancy(carNumber: 5, occupancyPercent: 28, level: .low, hasPMR: false, hasBikes: true, toiletState: .none)
            ],
            services: OnboardServices(
                hvacTemperatureC: 21.5,
                hvacStatus: "Optimal climate control (Tunnel Mode)",
                wifiStatus: "No cellular signal · Live via local BLE",
                wifiConnected: false,
                cafeStatus: nil,
                cafeCarNumber: nil,
                accessibilityStatus: "PMR boarding ramp ready · Car 3",
                doorsSide: "Right"
            ),
            timestamp: now
        )
    }

    public static func aveS103Telemetry(now: TimeInterval = Date().timeIntervalSince1970) -> OnboardTelemetryPayload {
        OnboardTelemetryPayload(
            beaconId: "BLE-TRAIN-S103-03102-C4",
            serviceMode: .largaDistancia,
            trainSeries: "AVE S-103 Series (Siemens Velaro)",
            trainNumber: "03102",
            lineCode: "AVE",
            origin: "Madrid Puerta de Atocha",
            destination: "Barcelona Sants",
            detectedCarNumber: 4,
            speedKmh: 162,
            maxSpeedKmh: 310,
            inTunnel: false,
            ltv: LTVInfo(
                isActive: true,
                limitKmh: 160,
                normalKmh: 300,
                segmentName: "Madrid–Barcelona HSR · KP 61+200 (Guadalajara)",
                reason: "Preventive Adif TSR slowdown due to overhead catenary maintenance and crosswinds.",
                estimatedDelayMinutes: 6,
                adifCode: "LTV-LAV-108"
            ),
            nextStopName: "Zaragoza-Delicias",
            nextStopEtaMinutes: 41,
            distanceToNextStopKm: 138.4,
            delayMinutes: 6,
            stops: [
                UpcomingStop(stationId: "MAD-ATO", stationName: "Madrid Puerta de Atocha", etaMinutes: 0, scheduledTime: "11:30", isPassed: true, connections: ["Cercanías", "Metro"]),
                UpcomingStop(stationId: "ZAZ-DEL", stationName: "Zaragoza-Delicias", etaMinutes: 41, scheduledTime: "12:45", isNext: true, platform: 3, connections: ["Cercanías C-1", "AVE"]),
                UpcomingStop(stationId: "LLE-PIR", stationName: "Lleida-Pirineus", etaMinutes: 82, scheduledTime: "13:26", platform: 2, connections: ["Avant"]),
                UpcomingStop(stationId: "BCN-SAN", stationName: "Barcelona Sants", etaMinutes: 138, scheduledTime: "14:22", platform: 5, connections: ["Rodalies", "Metro"])
            ],
            cars: [
                CarOccupancy(carNumber: 1, occupancyPercent: 52, level: .medium, isQuietCar: true, toiletState: .available),
                CarOccupancy(carNumber: 2, occupancyPercent: 68, level: .medium, toiletState: .occupied),
                CarOccupancy(carNumber: 3, occupancyPercent: 84, level: .high, hasPMR: true, toiletState: .available),
                CarOccupancy(carNumber: 4, occupancyPercent: 48, level: .medium, toiletState: .available),
                CarOccupancy(carNumber: 5, occupancyPercent: 79, level: .high, toiletState: .outOfService),
                CarOccupancy(carNumber: 6, occupancyPercent: 64, level: .medium, toiletState: .available),
                CarOccupancy(carNumber: 7, occupancyPercent: 39, level: .low, toiletState: .available),
                CarOccupancy(carNumber: 8, occupancyPercent: 35, level: .low, isQuietCar: true, toiletState: .available)
            ],
            services: OnboardServices(
                hvacTemperatureC: 22.0,
                hvacStatus: "Stable cabin comfort (22.0 °C)",
                wifiStatus: "PlayRenfe BLE + Local portal active",
                wifiConnected: true,
                cafeStatus: "Café bar open · Car 4 (no queue)",
                cafeCarNumber: 4,
                accessibilityStatus: "Atendo assistance · PMR seat available",
                doorsSide: "Left"
            ),
            timestamp: now
        )
    }

    public static func trackChangePA(now: TimeInterval = Date().timeIntervalSince1970) -> PAAnnouncement {
        PAAnnouncement(
            id: "PA-ATO-TRACK-\(Int(now))",
            source: "Platform · Atocha Track 4",
            stationOrTrainLabel: "Station PA · BLE",
            urgency: .critical,
            textEs: "Atención viajeros: el tren de Cercanías C-4a con destino Alcobendas-San Sebastián de los Reyes efectuará su salida desde la Vía 6 por reorganización de tráfico.",
            translations: [
                "en": "Attention passengers: Cercanías train C-4a to Alcobendas-S.S. Reyes will now depart from Platform 6 due to traffic reorganization.",
                "fr": "Attention voyageurs : le train Cercanías C-4a à destination d'Alcobendas-S.S. Reyes partira voie 6 suite à une réorganisation du trafic.",
                "de": "Achtung Fahrgäste: Der Cercanías-Zug C-4a nach Alcobendas-S.S. Reyes fährt heute abweichend von Gleis 6 ab.",
                "ar": "انتباه المسافرين: قطار C-4a المتجه إلى ألكوبينداس سيغادر من الرصيف رقم 6 بسبب إعادة تنظيم حركة القطارات.",
                "zh": "各位旅客请注意：开往 Alcobendas-S.S. Reyes 的 C-4a 次近郊列车因调度调整，改在 6 号站台发车。",
                "uk": "Увага, пасажири: поїзд C-4a до Alcobendas-S.S. Reyes вирушатиме з колії 6 через зміну руху."
            ],
            confidence: 0.98,
            timestamp: now
        )
    }

    public static func ltvTunnelPA(now: TimeInterval = Date().timeIntervalSince1970) -> PAAnnouncement {
        PAAnnouncement(
            id: "PA-SOL-LTV-\(Int(now))",
            source: "Onboard · C-4a 27252",
            stationOrTrainLabel: "Train PA · Whisper BLE",
            urgency: .warning,
            textEs: "Estimados viajeros, circulamos a velocidad reducida entre Sol y Nuevos Ministerios debido a una limitación temporal de velocidad de Adif. Demora estimada de 4 minutos.",
            translations: [
                "en": "Dear passengers, we are running at reduced speed between Sol and Nuevos Ministerios due to a temporary Adif speed restriction. Estimated delay: 4 minutes.",
                "fr": "Chers voyageurs, nous circulons à vitesse réduite entre Sol et Nuevos Ministerios en raison d'une limitation temporaire de vitesse Adif. Retard estimé : 4 minutes.",
                "de": "Sehr geehrte Fahrgäste, zwischen Sol und Nuevos Ministerios fahren wir wegen einer vorübergehenden Geschwindigkeitsbegrenzung von Adif langsamer. Voraussichtliche Verspätung: 4 Minuten.",
                "ar": "أعزاءنا المسافرين، نسير بسرعة منخفضة بين سول ونويفوس مينيستيريوس بسبب تحديد مؤقت للسرعة من Adif. التأخير المتوقع ٤ دقائق.",
                "zh": "各位乘客，由于 Adif 临时限速，列车在 Sol 与 Nuevos Ministerios 区间降速运行，预计晚点 4 分钟。",
                "uk": "Шановні пасажири, між станціями Sol та Nuevos Ministerios ми рухаємося зі зниженою швидкістю через тимчасове обмеження Adif. Орієнтовна затримка 4 хв."
            ],
            confidence: 0.96,
            timestamp: now
        )
    }

    public static func nextStopSolPA(now: TimeInterval = Date().timeIntervalSince1970) -> PAAnnouncement {
        PAAnnouncement(
            id: "PA-NEXT-SOL-\(Int(now))",
            source: "Onboard · C-4a 27252",
            stationOrTrainLabel: "Train PA · BLE",
            urgency: .info,
            textEs: "Próxima parada: Nuevos Ministerios. Correspondencia con líneas C-1, C-2, C-7, C-8, C-10 y Metro. Apertura de puertas por el lado derecho.",
            translations: [
                "en": "Next stop: Nuevos Ministerios. Connections with lines C-1, C-2, C-7, C-8, C-10 and Metro. Doors will open on the right.",
                "fr": "Prochain arrêt : Nuevos Ministerios. Correspondances avec les lignes C-1, C-2, C-7, C-8, C-10 et Métro. Ouverture des portes à droite.",
                "de": "Nächster Halt: Nuevos Ministerios. Umsteigemöglichkeit zu den Linien C-1, C-2, C-7, C-8, C-10 und Metro. Ausstieg rechts.",
                "ar": "المحطة القادمة: نويفوس مينيستيريوس. تتوفر تحويلات مع خطوط C-1 و C-2 و C-7 و C-8 و C-10 والمترو. ستُفتح الأبواب من الجهة اليمنى.",
                "zh": "下一站：Nuevos Ministerios。可换乘 C-1、C-2、C-7、C-8、C-10 号线及地铁。右侧车门即将开启。",
                "uk": "Наступна зупинка: Nuevos Ministerios. Пересадка на лінії C-1, C-2, C-7, C-8, C-10 та метро. Двері відчиняться праворуч."
            ],
            confidence: 0.99,
            timestamp: now
        )
    }

    public static func aveCafePA(now: TimeInterval = Date().timeIntervalSince1970) -> PAAnnouncement {
        PAAnnouncement(
            id: "PA-AVE-CAFE-\(Int(now))",
            source: "Onboard · AVE 03102",
            stationOrTrainLabel: "AVE S-103 PA · BLE",
            urgency: .info,
            textEs: "Les informamos que el coche cafetería número 4 permanece abierto. Durante los próximos kilómetros reduciremos a 160 km/h por limitación temporal de Adif cerca de Guadalajara.",
            translations: [
                "en": "Please be advised that café car 4 is open. Over the next kilometers we will slow to 160 km/h due to a temporary Adif speed restriction near Guadalajara.",
                "fr": "Nous vous informons que la voiture-bar numéro 4 est ouverte. Nous réduirons à 160 km/h près de Guadalajara suite à une limitation temporaire Adif.",
                "de": "Wir informieren Sie, dass der Speisewagen 4 geöffnet ist. Bei Guadalajara reduzieren wir aufgrund einer Adif-Langsamfahrstelle auf 160 km/h.",
                "ar": "نحيطكم علماً بأن عربة المقهى رقم ٤ مفتوحة. سنخفض السرعة إلى ١٦٠ كم/س بالقرب من غوادالاخارا بسبب تحديد مؤقت للسرعة.",
                "zh": "请各位旅客注意，4 号餐车现已开放。列车将在瓜达拉哈拉附近因 Adif 临时限速降至 160 公里/小时。",
                "uk": "Повідомляємо, що вагон-кафе №4 відчинено. Поблизу Гвадалахари швидкість буде знижено до 160 км/год через обмеження Adif."
            ],
            confidence: 0.97,
            timestamp: now
        )
    }

    public static func controlAtochaConfirmed(now: TimeInterval = Date().timeIntervalSince1970) -> RemoteControlEvent {
        RemoteControlEvent(
            id: "CTRL-CONF-\(Int(now))",
            timestamp: now,
            displayMode: "platform",
            accentStyle: "green",
            lineCode: "C-4a",
            trainNumber: "27252",
            destination: "Alcobendas-S.S. Reyes",
            serviceTitle: "Madrid-Atocha · Platform 4",
            headline: "THIS IS YOUR TRAIN · TRACK 4",
            subheadline: "Verified by platform BLE beacon · Arriving in 25 s",
            nextStopName: "Madrid-Atocha Cercanías",
            etaMinutes: 1,
            speedKmh: 18,
            progress: 0.15,
            ltvActive: false,
            ltvLimitKmh: 90,
            ltvReason: "",
            delayMinutes: 0,
            doorsSide: "Right",
            inTunnel: false,
            compactRightText: "TRK 4 ✓",
            latestPASubtitle: "",
            platformAlert: "",
            sendNotification: true,
            notificationTitle: "This is your train · Platform 4",
            notificationBody: "C-4a #27252 to Alcobendas-S.S. Reyes is entering Platform 4 (verified via BLE).",
            urgency: .info
        )
    }

    public static func controlAtochaTrackChange(now: TimeInterval = Date().timeIntervalSince1970) -> RemoteControlEvent {
        RemoteControlEvent(
            id: "CTRL-CHG-\(Int(now))",
            timestamp: now,
            displayMode: "platform",
            accentStyle: "red",
            lineCode: "C-4a",
            trainNumber: "27252",
            destination: "Alcobendas-S.S. Reyes",
            serviceTitle: "Madrid-Atocha · Track Alert",
            headline: "MOVE TO PLATFORM 6",
            subheadline: "C-3 Aranjuez (+7 min) is occupying Track 4 right now",
            nextStopName: "Platform 6 (Reassigned)",
            etaMinutes: 2,
            speedKmh: 0,
            progress: 0.25,
            ltvActive: false,
            ltvLimitKmh: 90,
            ltvReason: "",
            delayMinutes: 2,
            doorsSide: "Right",
            inTunnel: false,
            compactRightText: "TRK 6!",
            latestPASubtitle: "",
            platformAlert: "NOT YOUR TRAIN on Track 4 (C-3). Your C-4a departs from Platform 6.",
            sendNotification: true,
            notificationTitle: "Track Change · Go to Platform 6",
            notificationBody: "Do not board Track 4 (C-3 Aranjuez). Your C-4a to Alcobendas now leaves from Platform 6.",
            urgency: .critical
        )
    }

    public static func controlSolTunnelLTV(now: TimeInterval = Date().timeIntervalSince1970) -> RemoteControlEvent {
        let telemetry = solTunnelLTV(now: now)
        return RemoteControlEvent(
            id: "CTRL-SOL-\(Int(now))",
            timestamp: now,
            displayMode: "onboard",
            accentStyle: "amber",
            lineCode: telemetry.lineCode,
            trainNumber: telemetry.trainNumber,
            destination: telemetry.destination,
            serviceTitle: "Cercanías · 465 Civia",
            headline: telemetry.nextStopName,
            subheadline: "In \(telemetry.nextStopEtaMinutes) min · Doors \(telemetry.services.doorsSide)",
            nextStopName: telemetry.nextStopName,
            etaMinutes: telemetry.nextStopEtaMinutes,
            speedKmh: telemetry.speedKmh,
            progress: 0.58,
            ltvActive: telemetry.ltv.isActive,
            ltvLimitKmh: telemetry.ltv.limitKmh,
            ltvReason: telemetry.ltv.reason,
            delayMinutes: telemetry.delayMinutes,
            doorsSide: telemetry.services.doorsSide,
            inTunnel: telemetry.inTunnel,
            compactRightText: "\(telemetry.nextStopEtaMinutes)m · \(telemetry.speedKmh)",
            latestPASubtitle: "",
            platformAlert: "",
            sendNotification: true,
            notificationTitle: "Tunnel BLE · Adif TSR \(telemetry.ltv.limitKmh) km/h",
            notificationBody: "Running through Sol Tunnel at \(telemetry.speedKmh) km/h (+\(telemetry.delayMinutes) min). Next: \(telemetry.nextStopName).",
            urgency: .warning
        )
    }

    public static func controlAVES103(now: TimeInterval = Date().timeIntervalSince1970) -> RemoteControlEvent {
        let telemetry = aveS103Telemetry(now: now)
        return RemoteControlEvent(
            id: "CTRL-AVE-\(Int(now))",
            timestamp: now,
            displayMode: "onboard",
            accentStyle: "purple",
            lineCode: telemetry.lineCode,
            trainNumber: telemetry.trainNumber,
            destination: telemetry.destination,
            serviceTitle: "AVE S-103 Velaro",
            headline: telemetry.nextStopName,
            subheadline: "In \(telemetry.nextStopEtaMinutes) min · Café Car 4 open · Doors \(telemetry.services.doorsSide)",
            nextStopName: telemetry.nextStopName,
            etaMinutes: telemetry.nextStopEtaMinutes,
            speedKmh: telemetry.speedKmh,
            progress: 0.42,
            ltvActive: telemetry.ltv.isActive,
            ltvLimitKmh: telemetry.ltv.limitKmh,
            ltvReason: telemetry.ltv.reason,
            delayMinutes: telemetry.delayMinutes,
            doorsSide: telemetry.services.doorsSide,
            inTunnel: telemetry.inTunnel,
            compactRightText: "\(telemetry.nextStopEtaMinutes)m · \(telemetry.speedKmh)",
            latestPASubtitle: "",
            platformAlert: "",
            sendNotification: true,
            notificationTitle: "AVE S-103 · \(telemetry.speedKmh) km/h",
            notificationBody: "Approaching Guadalajara TSR (160 km/h). Café Bar Car 4 is open. Next stop: \(telemetry.nextStopName).",
            urgency: .info
        )
    }

    public static func controlPAAnnouncement(
        _ pa: PAAnnouncement,
        language: AppLanguage = .en,
        sendNotification: Bool = true
    ) -> RemoteControlEvent {
        let translated = pa.text(for: language)
        let style: String = {
            switch pa.urgency {
            case .critical: return "red"
            case .warning: return "amber"
            case .info: return "purple"
            }
        }()
        return RemoteControlEvent(
            id: "CTRL-\(pa.id)",
            timestamp: pa.timestamp,
            displayMode: "pa",
            accentStyle: style,
            lineCode: pa.source.contains("AVE") ? "AVE" : "C-4a",
            trainNumber: pa.source.contains("AVE") ? "03102" : "27252",
            destination: pa.source.contains("AVE") ? "Barcelona Sants" : "Alcobendas-S.S. Reyes",
            serviceTitle: pa.stationOrTrainLabel,
            headline: "LIVE PA CAPTION (\(language.shortCode))",
            subheadline: pa.source,
            nextStopName: "Nuevos Ministerios",
            etaMinutes: 4,
            speedKmh: 42,
            progress: 0.65,
            ltvActive: pa.urgency == .warning,
            ltvLimitKmh: 45,
            ltvReason: pa.urgency == .warning ? translated : "",
            delayMinutes: pa.urgency == .warning ? 4 : 0,
            doorsSide: "Right",
            inTunnel: true,
            compactRightText: "LIVE PA",
            latestPASubtitle: translated,
            platformAlert: pa.urgency == .critical ? translated : "",
            sendNotification: sendNotification,
            notificationTitle: "\(pa.stationOrTrainLabel) (\(pa.urgency.label))",
            notificationBody: translated,
            urgency: pa.urgency
        )
    }
}
