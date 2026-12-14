import Foundation

/// Categories for built-in AVE 02076 demo simulations (Live Update & Lock Screen alerts).
public enum AVESimulationCategory: String, Sendable, CaseIterable {
    case boarding
    case stop
    case delay
    case service
    case transfer
    case arrival

    public func title(for language: PALanguage) -> String {
        switch (self, language) {
        case (.boarding, .es): return "Salida"
        case (.boarding, .gl): return "Saída"
        case (.boarding, .ja): return "発車"

        case (.stop, .es): return "Próxima parada"
        case (.stop, .gl): return "Próxima parada"
        case (.stop, .ja): return "次の停車駅"

        case (.delay, .es): return "Incidencia · Retraso"
        case (.delay, .gl): return "Incidencia · Atraso"
        case (.delay, .ja): return "運行支障 · 遅延"

        case (.service, .es): return "Servicio a bordo"
        case (.service, .gl): return "Servizo a bordo"
        case (.service, .ja): return "車内サービス"

        case (.transfer, .es): return "Cambio de vía"
        case (.transfer, .gl): return "Cambio de vía"
        case (.transfer, .ja): return "番線変更"

        case (.arrival, .es): return "Llegada"
        case (.arrival, .gl): return "Chegada"
        case (.arrival, .ja): return "到着"
        }
    }
}

/// Self-contained AVE 02076 PA scenario used for offline demos and App Store review without physical hardware.
public struct AVESimulationScenario: Identifiable, Equatable, Sendable {
    public let id: String
    public let titles: [String: String]
    public let subtitles: [String: String]
    public let category: AVESimulationCategory
    public let symbolName: String
    public let minute: Int
    public let delay: Int
    public let isUrgent: Bool
    public let translations: [String: String]

    public var title: String {
        title(for: .es)
    }

    public var subtitle: String {
        subtitle(for: .es)
    }

    public init(
        id: String,
        titles: [String: String],
        subtitles: [String: String],
        category: AVESimulationCategory,
        symbolName: String,
        minute: Int,
        delay: Int,
        isUrgent: Bool,
        translations: [String: String]
    ) {
        self.id = id
        self.titles = titles
        self.subtitles = subtitles
        self.category = category
        self.symbolName = symbolName
        self.minute = minute
        self.delay = delay
        self.isUrgent = isUrgent
        self.translations = translations
    }

    public func title(for language: PALanguage) -> String {
        titles[language.rawValue] ?? titles["es"] ?? ""
    }

    public func subtitle(for language: PALanguage) -> String {
        subtitles[language.rawValue] ?? subtitles["es"] ?? ""
    }

    public func text(for language: PALanguage) -> String {
        translations[language.rawValue] ?? translations["es"] ?? ""
    }
}

/// Preset for simulating live BLE v2 Train Status telemetry frames (`TL\x02\x05`).
public struct AVESimulatedTrainStatusPreset: Identifiable, Equatable, Sendable {
    public let id: String
    public let state: TrainState
    public let speedKmh: Int
    public let delayMinutes: Int
    public let flags: UInt8
    public let nextStopIndex: UInt8
    public let symbolName: String
    public let titles: [String: String]
    public let subtitles: [String: String]

    public init(
        id: String,
        state: TrainState,
        speedKmh: Int,
        delayMinutes: Int,
        flags: UInt8,
        nextStopIndex: UInt8,
        symbolName: String,
        titles: [String: String],
        subtitles: [String: String]
    ) {
        self.id = id
        self.state = state
        self.speedKmh = speedKmh
        self.delayMinutes = delayMinutes
        self.flags = flags
        self.nextStopIndex = nextStopIndex
        self.symbolName = symbolName
        self.titles = titles
        self.subtitles = subtitles
    }

    public func title(for language: PALanguage) -> String {
        titles[language.rawValue] ?? titles["es"] ?? ""
    }

    public func subtitle(for language: PALanguage) -> String {
        subtitles[language.rawValue] ?? subtitles["es"] ?? ""
    }

    public var isAlert: Bool {
        state == .parado || state == .detenidoIncidencia || delayMinutes > 0
    }
}

/// Curated AVE 02076 Madrid–Granada scenarios routed through real Pico 2 W BLE v2 encoders/decoders.
public enum AVESimulationCatalog {
    public static let scenarios: [AVESimulationScenario] = [
        AVESimulationScenario(
            id: "boardingAtocha",
            titles: [
                "es": "Salida · Madrid-Puerta de Atocha",
                "gl": "Saída · Madrid-Puerta de Atocha",
                "ja": "発車 · マドリード＝アトーチャ駅"
            ],
            subtitles: [
                "es": "Min 2 · En hora · Confirmación de tren y coche",
                "gl": "Min 2 · En hora · Confirmación de tren e coche",
                "ja": "2分経過 · 定刻 · 列車・号車の案内"
            ],
            category: .boarding,
            symbolName: "tram.fill",
            minute: 2,
            delay: 0,
            isUrgent: false,
            translations: [
                "es": "Bienvenidos a bordo del AVE 02076 con destino Granada. Próxima parada: Córdoba.",
                "gl": "Benvidos a bordo do AVE 02076 con destino Granada. Próxima parada: Córdoba.",
                "ja": "グラナダ行きAVE 02076へご乗車ありがとうございます。次の停車駅はコルドバです。"
            ]
        ),
        AVESimulationScenario(
            id: "approachingCordoba",
            titles: [
                "es": "Próxima parada · Córdoba",
                "gl": "Próxima parada · Córdoba",
                "ja": "次の停車駅 · コルドバ"
            ],
            subtitles: [
                "es": "Min 96 · 9 min a Córdoba · Apertura de puertas",
                "gl": "Min 96 · 9 min a Córdoba · Apertura de portas",
                "ja": "96分経過 · 到着まで9分 · ドア開扉案内"
            ],
            category: .stop,
            symbolName: "mappin.and.ellipse",
            minute: 96,
            delay: 0,
            isUrgent: false,
            translations: [
                "es": "Próxima parada, Córdoba, en 9 minutos. Salida por el andén de la derecha.",
                "gl": "Próxima parada, Córdoba, en 9 minutos. Saída pola plataforma da dereita.",
                "ja": "まもなくコルドバ、あと9分で到着します。出口は右側です。"
            ]
        ),
        AVESimulationScenario(
            id: "trackWorksDelay",
            titles: [
                "es": "Obras · Retraso +8 min (LTV)",
                "gl": "Obras · Atraso +8 min (LTV)",
                "ja": "工事 · +8分遅延 (速度制限)"
            ],
            subtitles: [
                "es": "Min 118 · +8 min · Aviso urgente y badge naranja",
                "gl": "Min 118 · +8 min · Aviso urxente e distintivo laranxa",
                "ja": "118分経過 · +8分遅延 · 緊急お知らせ"
            ],
            category: .delay,
            symbolName: "exclamationmark.triangle.fill",
            minute: 118,
            delay: 8,
            isUrgent: true,
            translations: [
                "es": "Aviso: retraso estimado de 8 minutos por limitación temporal de velocidad entre Córdoba y Puente Genil.",
                "gl": "Aviso: atraso estimado de 8 minutos por limitación temporal de velocidade entre Córdoba e Puente Genil.",
                "ja": "お知らせ：コルドバ〜プエンテ・ヘニル間の一時的な速度制限により、約8分の遅れが見込まれます。"
            ]
        ),
        AVESimulationScenario(
            id: "cafeService",
            titles: [
                "es": "Servicio a bordo · Coche 4",
                "gl": "Servizo a bordo · Coche 4",
                "ja": "車内サービス · 4号車カフェ"
            ],
            subtitles: [
                "es": "Min 136 · En hora · Cafetería y aseos",
                "gl": "Min 136 · En hora · Cafetería e aseos",
                "ja": "136分経過 · 定刻 · カフェ・トイレ案内"
            ],
            category: .service,
            symbolName: "cup.and.saucer.fill",
            minute: 136,
            delay: 0,
            isUrgent: false,
            translations: [
                "es": "La cafetería situada en el coche 4 permanece abierta. Aseos accesibles disponibles en los coches 3 y 5.",
                "gl": "A cafetería situada no coche 4 permanece aberta. Aseos accesibles dispoñibles nos coches 3 e 5.",
                "ja": "4号車のカフェテリアが営業中です。バリアフリートイレは3号車と5号車にございます。"
            ]
        ),
        AVESimulationScenario(
            id: "antequeraTransfer",
            titles: [
                "es": "Cambio de vía · Antequera AV",
                "gl": "Cambio de vía · Antequera AV",
                "ja": "番線変更 · アンテケーラAV"
            ],
            subtitles: [
                "es": "Min 158 · +8 min · Aviso de enlace en vía 2",
                "gl": "Min 158 · +8 min · Aviso de enlace na vía 2",
                "ja": "158分経過 · +8分遅延 · 2番線乗り換え案内"
            ],
            category: .transfer,
            symbolName: "arrow.triangle.branch",
            minute: 158,
            delay: 8,
            isUrgent: true,
            translations: [
                "es": "Cambio de última hora en Antequera AV: los viajeros con enlace deben dirigirse a la vía 2 desde el coche 5.",
                "gl": "Cambio de última hora en Antequera AV: os viaxeiros con enlace deben dirixirse á vía 2 dende o coche 5.",
                "ja": "アンテケーラAVでの直前番線変更：お乗り換えのお客様は5号車から2番線へお進みください。"
            ]
        ),
        AVESimulationScenario(
            id: "arrivingGranada",
            titles: [
                "es": "Llegada · Granada",
                "gl": "Chegada · Granada",
                "ja": "終点到着 · グラナダ"
            ],
            subtitles: [
                "es": "Min 208 · En hora · Últimos 6 minutos",
                "gl": "Min 208 · En hora · Últimos 6 minutos",
                "ja": "208分経過 · 定刻 · 到着まで6分"
            ],
            category: .arrival,
            symbolName: "flag.checkered",
            minute: 208,
            delay: 0,
            isUrgent: false,
            translations: [
                "es": "Llegada a Granada en 6 minutos, final de trayecto. Comprueben que no olvidan sus pertenencias.",
                "gl": "Chegada a Granada en 6 minutos, final do traxecto. Comproben que non esquecen as súas pertenzas.",
                "ja": "あと6分で終点のグラナダに到着します。お忘れ物のないようお確かめください。"
            ]
        )
    ]

    public static let guidedStoryIDs: [String] = [
        "approachingCordoba",
        "trackWorksDelay",
        "antequeraTransfer",
        "arrivingGranada"
    ]

    public static var guidedStory: [AVESimulationScenario] {
        guidedStoryIDs.compactMap { id in
            scenarios.first { $0.id == id }
        }
    }

    public static let trainStatusPresets: [AVESimulatedTrainStatusPreset] = [
        AVESimulatedTrainStatusPreset(
            id: "runningNormal",
            state: .enMarcha,
            speedKmh: 250,
            delayMinutes: 0,
            flags: 0,
            nextStopIndex: 1,
            symbolName: "gauge.with.dots.needle.67percent",
            titles: [
                "es": "En marcha · 250 km/h",
                "gl": "En marcha · 250 km/h",
                "ja": "走行中 · 250 km/h"
            ],
            subtitles: [
                "es": "En hora · Vía libre",
                "gl": "En hora · Vía libre",
                "ja": "定刻運転 · 通常走行"
            ]
        ),
        AVESimulatedTrainStatusPreset(
            id: "tunnelSpeedLimit",
            state: .retrasado,
            speedKmh: 160,
            delayMinutes: 8,
            flags: TrainStatus.flagTunnel | TrainStatus.flagTSR,
            nextStopIndex: 2,
            symbolName: "exclamationmark.triangle",
            titles: [
                "es": "Túnel + Limitación · +8 min",
                "gl": "Túnel + Limitación · +8 min",
                "ja": "トンネル・速度制限 · +8分"
            ],
            subtitles: [
                "es": "160 km/h · Retraso +8 min",
                "gl": "160 km/h · Atraso +8 min",
                "ja": "160 km/h · +8分遅延"
            ]
        ),
        AVESimulatedTrainStatusPreset(
            id: "stoppedIncident",
            state: .detenidoIncidencia,
            speedKmh: 0,
            delayMinutes: 12,
            flags: TrainStatus.flagTunnel | TrainStatus.flagTSR,
            nextStopIndex: 2,
            symbolName: "octagon.fill",
            titles: [
                "es": "Detenido por incidencia",
                "gl": "Detido por incidencia",
                "ja": "トラブルにより停車中"
            ],
            subtitles: [
                "es": "0 km/h · Lanza alerta automática",
                "gl": "0 km/h · Lanza alerta automática",
                "ja": "0 km/h · 自動通知を発信"
            ]
        ),
        AVESimulatedTrainStatusPreset(
            id: "atStationDoorsOpen",
            state: .enEstacion,
            speedKmh: 0,
            delayMinutes: 0,
            flags: TrainStatus.flagDoorsOpen,
            nextStopIndex: 1,
            symbolName: "door.left.hand.open",
            titles: [
                "es": "En estación · Puertas abiertas",
                "gl": "Na estación · Portas abertas",
                "ja": "駅停車中 · ドア開放中"
            ],
            subtitles: [
                "es": "0 km/h · Pausa marcha",
                "gl": "0 km/h · Pausa marcha",
                "ja": "0 km/h · 停車"
            ]
        )
    ]

    /// Encodes the scenario using the exact Pico 2 W wire format (`0xFFFF` + `TL\x02\x04` + CRC32 + `TL6` zlib)
    /// and embeds a `"_id"` nonce matching `megafonia/server.py` so repeated simulations produce distinct CRC32 IDs.
    public static func encodeSimulatedPicoFrames(for scenario: AVESimulationScenario, nonce: UInt64) -> [Data] {
        var payload: [String: Any] = scenario.translations
        payload["_id"] = nonce
        guard let jsonData = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]) else {
            return []
        }
        return PicoV2PAEncoder.encode(payloadData: jsonData, compress: true, includeCompanyID: true)
    }

    /// Reassembles simulated BLE v2 frames using the production `PicoV2FragmentsAssembler`.
    public static func decodeSimulatedPicoFrames(_ frames: [Data]) -> PicoDecodedNotice? {
        let assembler = PicoV2FragmentsAssembler()
        var assembled: PicoDecodedNotice?
        for frame in frames {
            if let notice = assembler.accept(manufacturerData: frame) {
                assembled = notice
            }
        }
        return assembled
    }
}
