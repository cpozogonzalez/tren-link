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
        case (.boarding, .en): return "Departure"
        case (.boarding, .fr): return "Départ"
        case (.boarding, .ca): return "Sortida"
        case (.boarding, .eu): return "Irteera"
        case (.boarding, .gl): return "Saída"

        case (.stop, .es): return "Próxima parada"
        case (.stop, .en): return "Next stop"
        case (.stop, .fr): return "Prochain arrêt"
        case (.stop, .ca): return "Pròxima parada"
        case (.stop, .eu): return "Hurrengo geltokia"
        case (.stop, .gl): return "Próxima parada"

        case (.delay, .es): return "Incidencia · Retraso"
        case (.delay, .en): return "Incident · Delay"
        case (.delay, .fr): return "Incident · Retard"
        case (.delay, .ca): return "Incidència · Retard"
        case (.delay, .eu): return "Gorabehera · Atzerapena"
        case (.delay, .gl): return "Incidencia · Atraso"

        case (.service, .es): return "Servicio a bordo"
        case (.service, .en): return "Onboard service"
        case (.service, .fr): return "Service à bord"
        case (.service, .ca): return "Servei a bord"
        case (.service, .eu): return "Treneko zerbitzua"
        case (.service, .gl): return "Servizo a bordo"

        case (.transfer, .es): return "Cambio de vía"
        case (.transfer, .en): return "Platform change"
        case (.transfer, .fr): return "Changement de voie"
        case (.transfer, .ca): return "Canvi de via"
        case (.transfer, .eu): return "Trenbide-aldaketa"
        case (.transfer, .gl): return "Cambio de vía"

        case (.arrival, .es): return "Llegada"
        case (.arrival, .en): return "Arrival"
        case (.arrival, .fr): return "Arrivée"
        case (.arrival, .ca): return "Arribada"
        case (.arrival, .eu): return "Iritsiera"
        case (.arrival, .gl): return "Chegada"
        }
    }
}

/// Self-contained AVE 02076 scenario used for offline demos and App Store review without physical hardware.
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

/// Curated AVE 02076 Madrid–Granada scenarios routed through the real Pico 2 W BLE v2 encoder/decoder.
public enum AVESimulationCatalog {
    public static let scenarios: [AVESimulationScenario] = [
        AVESimulationScenario(
            id: "boardingAtocha",
            titles: [
                "es": "Salida · Madrid-Puerta de Atocha",
                "en": "Departure · Madrid-Puerta de Atocha",
                "fr": "Départ · Madrid-Puerta de Atocha",
                "ca": "Sortida · Madrid-Puerta de Atocha",
                "eu": "Irteera · Madrid-Puerta de Atocha",
                "gl": "Saída · Madrid-Puerta de Atocha"
            ],
            subtitles: [
                "es": "Min 2 · En hora · Confirmación de tren y coche",
                "en": "Min 2 · On time · Train and coach confirmation",
                "fr": "Min 2 · À l'heure · Confirmation train et voiture",
                "ca": "Min 2 · Puntual · Confirmació de tren i cotxe",
                "eu": "2. min · Garaiz · Trenaren eta bagoiaren baieztapena",
                "gl": "Min 2 · En hora · Confirmación de tren e coche"
            ],
            category: .boarding,
            symbolName: "tram.fill",
            minute: 2,
            delay: 0,
            isUrgent: false,
            translations: [
                "es": "Bienvenidos a bordo del AVE 02076 con destino Granada. Próxima parada: Córdoba.",
                "en": "Welcome aboard AVE 02076 bound for Granada. Next stop: Córdoba.",
                "fr": "Bienvenue à bord de l'AVE 02076 à destination de Grenade. Prochain arrêt : Cordoue.",
                "ca": "Benvinguts a bord de l'AVE 02076 amb destinació Granada. Pròxima parada: Còrdova.",
                "eu": "Ongi etorri Granada helmuga duen AVE 02076 trenera. Hurrengo geltokia: Kordoba.",
                "gl": "Benvidos a bordo do AVE 02076 con destino Granada. Próxima parada: Córdoba."
            ]
        ),
        AVESimulationScenario(
            id: "approachingCordoba",
            titles: [
                "es": "Próxima parada · Córdoba",
                "en": "Next stop · Córdoba",
                "fr": "Prochain arrêt · Cordoue",
                "ca": "Pròxima parada · Còrdova",
                "eu": "Hurrengo geltokia · Kordoba",
                "gl": "Próxima parada · Córdoba"
            ],
            subtitles: [
                "es": "Min 96 · 9 min a Córdoba · Apertura de puertas",
                "en": "Min 96 · 9 min to Córdoba · Door opening side",
                "fr": "Min 96 · 9 min jusqu'à Cordoue · Ouverture des portes",
                "ca": "Min 96 · 9 min a Còrdova · Obertura de portes",
                "eu": "96. min · 9 min Kordobara · Ateak irekitzea",
                "gl": "Min 96 · 9 min a Córdoba · Apertura de portas"
            ],
            category: .stop,
            symbolName: "mappin.and.ellipse",
            minute: 96,
            delay: 0,
            isUrgent: false,
            translations: [
                "es": "Próxima parada, Córdoba, en 9 minutos. Salida por el andén de la derecha.",
                "en": "Next stop, Córdoba, in 9 minutes. Please exit on the right-hand platform.",
                "fr": "Prochain arrêt, Cordoue, dans 9 minutes. Descente par le quai de droite.",
                "ca": "Pròxima parada, Còrdova, en 9 minuts. Sortida per l'andana de la dreta.",
                "eu": "Hurrengo geltokia, Kordoba, 9 minutu barru. Irteera eskuineko nasatik.",
                "gl": "Próxima parada, Córdoba, en 9 minutos. Saída pola plataforma da dereita."
            ]
        ),
        AVESimulationScenario(
            id: "trackWorksDelay",
            titles: [
                "es": "Obras · Retraso +8 min (LTV)",
                "en": "Track works · +8 min delay (LTV)",
                "fr": "Travaux · Retard +8 min (LTV)",
                "ca": "Obres · Retard +8 min (LTV)",
                "eu": "Lanak · +8 min atzerapena (LTV)",
                "gl": "Obras · Atraso +8 min (LTV)"
            ],
            subtitles: [
                "es": "Min 118 · +8 min · Aviso urgente y badge naranja",
                "en": "Min 118 · +8 min · Urgent alert & amber badge",
                "fr": "Min 118 · +8 min · Alerte urgente et badge orange",
                "ca": "Min 118 · +8 min · Avís urgent i etiqueta taronja",
                "eu": "118. min · +8 min · Premiazko abisua eta ikur laranja",
                "gl": "Min 118 · +8 min · Aviso urxente e distintivo laranxa"
            ],
            category: .delay,
            symbolName: "exclamationmark.triangle.fill",
            minute: 118,
            delay: 8,
            isUrgent: true,
            translations: [
                "es": "Aviso: retraso estimado de 8 minutos por limitación temporal de velocidad entre Córdoba y Puente Genil.",
                "en": "Notice: estimated 8-minute delay due to a temporary speed restriction between Córdoba and Puente Genil.",
                "fr": "Information : retard estimé de 8 minutes en raison d'une limitation temporaire de vitesse vers Puente Genil.",
                "ca": "Avís: retard estimat de 8 minuts per limitació temporal de velocitat entre Còrdova i Puente Genil.",
                "eu": "Oharra: 8 minutuko atzerapena aurreikusten da Kordoba eta Puente Genil arteko abiadura-mugagatik.",
                "gl": "Aviso: atraso estimado de 8 minutos por limitación temporal de velocidade entre Córdoba e Puente Genil."
            ]
        ),
        AVESimulationScenario(
            id: "cafeService",
            titles: [
                "es": "Servicio a bordo · Coche 4",
                "en": "Onboard service · Coach 4",
                "fr": "Service à bord · Voiture 4",
                "ca": "Servei a bord · Cotxe 4",
                "eu": "Treneko zerbitzua · 4. bagoia",
                "gl": "Servizo a bordo · Coche 4"
            ],
            subtitles: [
                "es": "Min 136 · En hora · Cafetería y aseos",
                "en": "Min 136 · On time · Café-bar & restrooms",
                "fr": "Min 136 · À l'heure · Voiture-bar et toilettes",
                "ca": "Min 136 · Puntual · Cafeteria i lavabos",
                "eu": "136. min · Garaiz · Kafetegia eta komunak",
                "gl": "Min 136 · En hora · Cafetería e aseos"
            ],
            category: .service,
            symbolName: "cup.and.saucer.fill",
            minute: 136,
            delay: 0,
            isUrgent: false,
            translations: [
                "es": "La cafetería situada en el coche 4 permanece abierta. Aseos accesibles disponibles en los coches 3 y 5.",
                "en": "The café-bar in coach 4 is open. Accessible restrooms are available in coaches 3 and 5.",
                "fr": "La voiture-bar située en voiture 4 est ouverte. Toilettes accessibles en voitures 3 et 5.",
                "ca": "La cafeteria situada al cotxe 4 resta oberta. Lavabos accessibles disponibles als cotxes 3 i 5.",
                "eu": "4. bagoiko kafetegia irekita dago. Komun egokituak 3. eta 5. bagoietan daude erabilgarri.",
                "gl": "A cafetería situada no coche 4 permanece aberta. Aseos accesibles dispoñibles nos coches 3 e 5."
            ]
        ),
        AVESimulationScenario(
            id: "antequeraTransfer",
            titles: [
                "es": "Cambio de vía · Antequera AV",
                "en": "Platform change · Antequera AV",
                "fr": "Changement de voie · Antequera AV",
                "ca": "Canvi de via · Antequera AV",
                "eu": "Trenbide-aldaketa · Antequera AV",
                "gl": "Cambio de vía · Antequera AV"
            ],
            subtitles: [
                "es": "Min 158 · +8 min · Aviso de enlace en vía 2",
                "en": "Min 158 · +8 min · Connecting train on track 2",
                "fr": "Min 158 · +8 min · Correspondance sur la voie 2",
                "ca": "Min 158 · +8 min · Avís d'enllaç a la via 2",
                "eu": "158. min · +8 min · Lotura-abisua 2. trenbidean",
                "gl": "Min 158 · +8 min · Aviso de enlace na vía 2"
            ],
            category: .transfer,
            symbolName: "arrow.triangle.branch",
            minute: 158,
            delay: 8,
            isUrgent: true,
            translations: [
                "es": "Cambio de última hora en Antequera AV: los viajeros con enlace deben dirigirse a la vía 2 desde el coche 5.",
                "en": "Last-minute platform change at Antequera AV: connecting passengers should proceed to track 2 from coach 5.",
                "fr": "Changement de voie à Antequera AV : les voyageurs en correspondance sont priés de rejoindre la voie 2.",
                "ca": "Canvi de darrera hora a Antequera AV: els viatgers amb enllaç s'han de dirigir a la via 2 des del cotxe 5.",
                "eu": "Azken orduko trenbide-aldaketa Antequera AV-n: lotura duten bidaiariek 2. trenbidera joan behar dute.",
                "gl": "Cambio de última hora en Antequera AV: os viaxeiros con enlace deben dirixirse á vía 2 dende o coche 5."
            ]
        ),
        AVESimulationScenario(
            id: "arrivingGranada",
            titles: [
                "es": "Llegada · Granada",
                "en": "Arrival · Granada",
                "fr": "Arrivée · Grenade",
                "ca": "Arribada · Granada",
                "eu": "Iritsiera · Granada",
                "gl": "Chegada · Granada"
            ],
            subtitles: [
                "es": "Min 208 · En hora · Últimos 6 minutos",
                "en": "Min 208 · On time · Final 6 minutes",
                "fr": "Min 208 · À l'heure · 6 dernières minutes",
                "ca": "Min 208 · Puntual · Últims 6 minuts",
                "eu": "208. min · Garaiz · Azken 6 minutuak",
                "gl": "Min 208 · En hora · Últimos 6 minutos"
            ],
            category: .arrival,
            symbolName: "flag.checkered",
            minute: 208,
            delay: 0,
            isUrgent: false,
            translations: [
                "es": "Llegada a Granada en 6 minutos, final de trayecto. Comprueben que no olvidan sus pertenencias.",
                "en": "Arriving in Granada in 6 minutes, final destination. Please check you have all your belongings.",
                "fr": "Arrivée à Grenade dans 6 minutes, terminus du train. Veuillez vérifier vos effets personnels.",
                "ca": "Arribada a Granada en 6 minuts, final de trajecte. Comproveu que no oblideu les vostres pertinences.",
                "eu": "Granadara iritsiko gara 6 minutu barru, ibilbidearen amaiera. Egiaztatu zure gauza guztiak hartzen dituzula.",
                "gl": "Chegada a Granada en 6 minutos, final do traxecto. Comproben que non esquecen as súas pertenzas."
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
