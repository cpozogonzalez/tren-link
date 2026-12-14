import Foundation

/// Centralized 6-language UI, Live Activity, and Notification strings driven by `PALanguage`
/// (`es`, `en`, `fr`, `ca`, `eu`, `gl`) so switching language updates the entire app cohesively.
public struct AppStrings: Sendable {
    public let language: PALanguage

    // MARK: - Ticket Screen
    public let backAccessibility: String
    public let ticketTitle: String
    public let simulationsButton: String
    public let demoTicketTag: String
    public let demoBadge: String
    public let notValidForTravel: String
    public let fieldTrain: String
    public let fieldCoach: String
    public let fieldSeat: String
    public let bookingRefLabel: String
    public let enRutaButton: String

    // MARK: - Announcements & BLE
    public let showHistory: String
    public let hideHistory: String
    public let noAnnouncementsYet: String
    public let liveAlertsAccessibility: String
    public let bleAuthorizeNearby: String
    public let bleEnableNearby: String

    // MARK: - Route Screen & Map
    public let routeTitle: String
    public let viewTicket: String
    public let pauseSimulation: String
    public let repeatSimulation: String
    public let startSimulation: String
    public let continueSimulation: String
    public let zoomToTrain: String
    public let viewFullRoute: String
    public let onTimeBadge: String
    public let arrivedAtDestination: String
    public let nextStopLabel: String
    public let simulatedTripFinished: String
    public let showRouteStops: String
    public let hideRouteStops: String
    public let routeStopsTitle: String
    public let advanceNextStop: String
    public let simulateDelay: String
    public let clearDelay: String
    public let reset: String
    public let startLiveUpdate: String
    public let stopLiveUpdate: String
    public let openSimulationsFull: String

    // MARK: - Live Activity & Notifications Status
    public let liveActivityHeaderSubtitle: String
    public let notificationDefaultSubtitle: String
    public let liveActivityActive: String
    public let liveActivityInactive: String
    public let liveActivityStopped: String
    public let liveActivityDisabledInSettings: String
    public let liveActivityErrorPrefix: String
    public let notificationsAuthorized: String
    public let notificationsPending: String
    public let notificationsDisabledInSettings: String

    // MARK: - Simulation Center
    public let simulationsNavTitle: String
    public let closeButton: String
    public let statusPanelTitle: String
    public let liveActivityRowTitle: String
    public let notificationsRowTitle: String
    public let languageRowTitle: String
    public let actionStart: String
    public let actionStop: String
    public let actionAllow: String
    public let actionSettings: String
    public let actionCancel: String
    public let lockScreenDelayTitle: String
    public let lockScreenDelayHelp: String
    public let guidedStoryTitle: String
    public let guidedStoryDescription: String
    public let startGuidedStory: String
    public let stopGuidedStory: String
    public let scenariosSectionTitle: String
    public let simulateButton: String
    public let simulateIn5sButton: String
    public let quickControlsTitle: String
    public let quickNextStop: String
    public let quickAddDelay: String
    public let quickRemoveDelay: String
    public let clearAndResetButton: String

    // MARK: - Feedback
    public let feedbackLockPhoneNow: String
    public let feedbackStoryRunning: String
    public let feedbackHistoryReset: String

    public static func forLanguage(_ language: PALanguage) -> AppStrings {
        switch language {
        case .es: return es
        case .en: return en
        case .fr: return fr
        case .ca: return ca
        case .eu: return eu
        case .gl: return gl
        }
    }

    // MARK: - Formatted Helpers

    public func simulationsCountdownShort(seconds: Int) -> String {
        switch language {
        case .es, .ca, .gl: return "En \(seconds) s"
        case .en: return "In \(seconds)s"
        case .fr: return "Dans \(seconds) s"
        case .eu: return "\(seconds) s barru"
        }
    }

    public func openSimulationsCountdown(seconds: Int) -> String {
        switch language {
        case .es: return "Simulación en \(seconds) s · Abrir panel"
        case .en: return "Simulating in \(seconds)s · Open center"
        case .fr: return "Simulation dans \(seconds) s · Ouvrir"
        case .ca: return "Simulació en \(seconds) s · Obrir"
        case .eu: return "Simulazioa \(seconds) s barru · Ireki"
        case .gl: return "Simulación en \(seconds) s · Abrir"
        }
    }

    public func delayBadge(minutes: Int) -> String {
        "+\(minutes) min"
    }

    public func compactMinutes(_ minutes: Int) -> String {
        "\(minutes) min"
    }

    public func arrivalAt(time: String) -> String {
        switch language {
        case .es: return "Llegada a las \(time)"
        case .en: return "Arrives at \(time)"
        case .fr: return "Arrivée à \(time)"
        case .ca: return "Arribada a les \(time)"
        case .eu: return "Iritsiera \(time)(e)tan"
        case .gl: return "Chegada ás \(time)"
        }
    }

    public func etaSummary(toNext: Int, toDestination: Int) -> String {
        switch language {
        case .es: return "\(toNext) min a próxima parada · \(toDestination) min a destino"
        case .en: return "\(toNext) min to next stop · \(toDestination) min to destination"
        case .fr: return "\(toNext) min jusqu'au prochain arrêt · \(toDestination) min jusqu'au terminus"
        case .ca: return "\(toNext) min a la pròxima parada · \(toDestination) min a destinació"
        case .eu: return "\(toNext) min hurrengo geltokira · \(toDestination) min helmugara"
        case .gl: return "\(toNext) min á próxima parada · \(toDestination) min a destino"
        }
    }

    public func speedLabel(kmh: Int) -> String {
        switch language {
        case .es: return "Velocidad · \(kmh) km/h"
        case .en: return "Speed · \(kmh) km/h"
        case .fr: return "Vitesse · \(kmh) km/h"
        case .ca: return "Velocitat · \(kmh) km/h"
        case .eu: return "Abiadura · \(kmh) km/h"
        case .gl: return "Velocidade · \(kmh) km/h"
        }
    }

    public func liveActivitySummary(minutesToNext: Int, stopName: String, arrivalTime: String) -> String {
        switch language {
        case .es: return "\(minutesToNext) min a \(stopName) · Llegada \(arrivalTime)"
        case .en: return "\(minutesToNext) min to \(stopName) · Arrives \(arrivalTime)"
        case .fr: return "\(minutesToNext) min jusqu'à \(stopName) · Arrivée \(arrivalTime)"
        case .ca: return "\(minutesToNext) min a \(stopName) · Arribada \(arrivalTime)"
        case .eu: return "\(minutesToNext) min \(stopName) · Iritsiera \(arrivalTime)"
        case .gl: return "\(minutesToNext) min a \(stopName) · Chegada \(arrivalTime)"
        }
    }

    public func notificationTitle(language: PALanguage) -> String {
        "AVE 02076 · \(language.enRutaAlertTitle)"
    }

    public func sendingCountdownBanner(seconds: Int) -> String {
        switch language {
        case .es: return "Enviando en \(seconds) s · Bloquea el iPhone"
        case .en: return "Sending in \(seconds)s · Lock your iPhone"
        case .fr: return "Envoi dans \(seconds) s · Verrouillez l'iPhone"
        case .ca: return "Enviant en \(seconds) s · Bloqueja l'iPhone"
        case .eu: return "\(seconds) s barru bidaltzen · Blokeatu iPhonea"
        case .gl: return "Enviando en \(seconds) s · Bloquea o iPhone"
        }
    }

    public func guidedStoryBadge(count: Int) -> String {
        switch language {
        case .es, .gl: return "\(count) hitos"
        case .en: return "\(count) steps"
        case .fr: return "\(count) étapes"
        case .ca: return "\(count) fites"
        case .eu: return "\(count) mugarri"
        }
    }

    public func guidedStoryStep(current: Int, total: Int, title: String) -> String {
        switch language {
        case .es: return "Hito \(current)/\(total) · \(title)"
        case .en: return "Step \(current)/\(total) · \(title)"
        case .fr: return "Étape \(current)/\(total) · \(title)"
        case .ca: return "Fita \(current)/\(total) · \(title)"
        case .eu: return "Mugarria \(current)/\(total) · \(title)"
        case .gl: return "Fito \(current)/\(total) · \(title)"
        }
    }

    public func feedbackDeliveredLockScreen(title: String) -> String {
        switch language {
        case .es: return "Entregado en pantalla bloqueada: \(title)"
        case .en: return "Delivered on Lock Screen: \(title)"
        case .fr: return "Affiché sur l'écran verrouillé : \(title)"
        case .ca: return "Lliurat a la pantalla bloquejada: \(title)"
        case .eu: return "Blokeatutako pantailan emana: \(title)"
        case .gl: return "Entregado na pantalla bloqueada: \(title)"
        }
    }

    public func feedbackSent(title: String, frames: Int) -> String {
        switch language {
        case .es: return "Enviado: \(title) (\(frames) tramas BLE v2)"
        case .en: return "Sent: \(title) (\(frames) BLE v2 frames)"
        case .fr: return "Envoyé : \(title) (\(frames) trames BLE v2)"
        case .ca: return "Enviat: \(title) (\(frames) trames BLE v2)"
        case .eu: return "Bidalita: \(title) (\(frames) BLE v2 trama)"
        case .gl: return "Enviado: \(title) (\(frames) tramas BLE v2)"
        }
    }

    public func feedbackStoryStep(current: Int, total: Int, title: String) -> String {
        switch language {
        case .es: return "Hito \(current)/\(total): \(title)"
        case .en: return "Step \(current)/\(total): \(title)"
        case .fr: return "Étape \(current)/\(total) : \(title)"
        case .ca: return "Fita \(current)/\(total): \(title)"
        case .eu: return "Mugarria \(current)/\(total): \(title)"
        case .gl: return "Fito \(current)/\(total): \(title)"
        }
    }

    public func feedbackStoryFinished(count: Int) -> String {
        switch language {
        case .es: return "Secuencia completa finalizada (\(count) avisos)"
        case .en: return "Full sequence finished (\(count) alerts)"
        case .fr: return "Séquence complète terminée (\(count) avis)"
        case .ca: return "Seqüència completa finalitzada (\(count) avisos)"
        case .eu: return "Sekuentzia osoa amaitu da (\(count) abisu)"
        case .gl: return "Secuencia completa rematada (\(count) avisos)"
        }
    }

    // MARK: - Language Tables

    private static let es = AppStrings(
        language: .es,
        backAccessibility: "Volver",
        ticketTitle: "Tu billete",
        simulationsButton: "Simulaciones",
        demoTicketTag: "Billete de demostración",
        demoBadge: "DEMO",
        notValidForTravel: "Sin validez para viajar",
        fieldTrain: "Tren",
        fieldCoach: "Coche",
        fieldSeat: "Plaza",
        bookingRefLabel: "Localizador",
        enRutaButton: "En ruta",
        showHistory: "Ver historial de avisos",
        hideHistory: "Ocultar historial",
        noAnnouncementsYet: "Todavía no hay avisos.",
        liveAlertsAccessibility: "Avisos en directo",
        bleAuthorizeNearby: "Autoriza los dispositivos cercanos",
        bleEnableNearby: "Activa los dispositivos cercanos",
        routeTitle: "En ruta",
        viewTicket: "Ver billete",
        pauseSimulation: "Pausar simulación",
        repeatSimulation: "Repetir simulación acelerada",
        startSimulation: "Iniciar simulación acelerada",
        continueSimulation: "Continuar simulación acelerada",
        zoomToTrain: "Acercar al tren",
        viewFullRoute: "Ver trayecto",
        onTimeBadge: "En hora",
        arrivedAtDestination: "Llegada a destino",
        nextStopLabel: "Próxima parada",
        simulatedTripFinished: "Viaje simulado finalizado",
        showRouteStops: "Ver ruta",
        hideRouteStops: "Ocultar ruta",
        routeStopsTitle: "Paradas del trayecto",
        advanceNextStop: "Avanzar a la próxima parada",
        simulateDelay: "Simular +8 min",
        clearDelay: "Quitar retraso",
        reset: "Reiniciar",
        startLiveUpdate: "Activar Live Update",
        stopLiveUpdate: "Detener Live Update",
        openSimulationsFull: "Centro de simulaciones (Live Update y avisos)",
        liveActivityHeaderSubtitle: "AVE Madrid → Granada · Demo",
        notificationDefaultSubtitle: "AVE 02076 · Madrid → Granada",
        liveActivityActive: "Live Update activa",
        liveActivityInactive: "Inactiva",
        liveActivityStopped: "Detenida",
        liveActivityDisabledInSettings: "Activa Live Activities en Ajustes > TrenLink",
        liveActivityErrorPrefix: "Error Live Activity",
        notificationsAuthorized: "Autorizadas",
        notificationsPending: "Pendiente",
        notificationsDisabledInSettings: "Desactivadas en Ajustes",
        simulationsNavTitle: "Simulaciones · Demo",
        closeButton: "Cerrar",
        statusPanelTitle: "Estado de Live Update y notificaciones",
        liveActivityRowTitle: "Live Activity · Dynamic Island",
        notificationsRowTitle: "Notificaciones del sistema",
        languageRowTitle: "Idioma de avisos",
        actionStart: "Activar",
        actionStop: "Detener",
        actionAllow: "Permitir",
        actionSettings: "Ajustes",
        actionCancel: "Cancelar",
        lockScreenDelayTitle: "Entrega en 5 s (pantalla bloqueada)",
        lockScreenDelayHelp: "Actívalo, pulsa un escenario y bloquea el iPhone para ver el aviso y la Live Activity en la pantalla bloqueada.",
        guidedStoryTitle: "Secuencia guiada completa",
        guidedStoryDescription: "Encadena automáticamente parada en Córdoba, retraso +8 min por obras, cambio de vía en Antequera AV y llegada a Granada (cada 4,5 s).",
        startGuidedStory: "Iniciar secuencia automática",
        stopGuidedStory: "Detener secuencia automática",
        scenariosSectionTitle: "Escenarios de Live Update y avisos",
        simulateButton: "Simular",
        simulateIn5sButton: "En 5 s",
        quickControlsTitle: "Controles rápidos del trayecto",
        quickNextStop: "Próxima parada",
        quickAddDelay: "Retraso +8 min",
        quickRemoveDelay: "Quitar retraso",
        clearAndResetButton: "Limpiar avisos y reiniciar",
        feedbackLockPhoneNow: "Bloquea el iPhone ahora: llegará en 5 s",
        feedbackStoryRunning: "Secuencia automática en curso…",
        feedbackHistoryReset: "Historial y simulación reiniciados"
    )

    private static let en = AppStrings(
        language: .en,
        backAccessibility: "Back",
        ticketTitle: "Your ticket",
        simulationsButton: "Simulations",
        demoTicketTag: "Demo ticket",
        demoBadge: "DEMO",
        notValidForTravel: "Not valid for travel",
        fieldTrain: "Train",
        fieldCoach: "Coach",
        fieldSeat: "Seat",
        bookingRefLabel: "Booking ref.",
        enRutaButton: "On route",
        showHistory: "View alert history",
        hideHistory: "Hide history",
        noAnnouncementsYet: "No alerts yet.",
        liveAlertsAccessibility: "Live alerts",
        bleAuthorizeNearby: "Allow nearby Bluetooth access",
        bleEnableNearby: "Turn on Bluetooth to scan",
        routeTitle: "On route",
        viewTicket: "View ticket",
        pauseSimulation: "Pause simulation",
        repeatSimulation: "Replay fast simulation",
        startSimulation: "Start fast simulation",
        continueSimulation: "Resume fast simulation",
        zoomToTrain: "Zoom to train",
        viewFullRoute: "Full route",
        onTimeBadge: "On time",
        arrivedAtDestination: "Arrived at destination",
        nextStopLabel: "Next stop",
        simulatedTripFinished: "Simulated trip finished",
        showRouteStops: "Show stops",
        hideRouteStops: "Hide stops",
        routeStopsTitle: "Route stops",
        advanceNextStop: "Advance to next stop",
        simulateDelay: "Simulate +8 min",
        clearDelay: "Clear delay",
        reset: "Reset",
        startLiveUpdate: "Start Live Update",
        stopLiveUpdate: "Stop Live Update",
        openSimulationsFull: "Simulation center (Live Update & alerts)",
        liveActivityHeaderSubtitle: "AVE Madrid → Granada · Demo",
        notificationDefaultSubtitle: "AVE 02076 · Madrid → Granada",
        liveActivityActive: "Live Update active",
        liveActivityInactive: "Inactive",
        liveActivityStopped: "Stopped",
        liveActivityDisabledInSettings: "Enable Live Activities in Settings > TrenLink",
        liveActivityErrorPrefix: "Live Activity error",
        notificationsAuthorized: "Authorized",
        notificationsPending: "Pending",
        notificationsDisabledInSettings: "Disabled in Settings",
        simulationsNavTitle: "Simulations · Demo",
        closeButton: "Close",
        statusPanelTitle: "Live Update & notification status",
        liveActivityRowTitle: "Live Activity · Dynamic Island",
        notificationsRowTitle: "System notifications",
        languageRowTitle: "App & alert language",
        actionStart: "Enable",
        actionStop: "Stop",
        actionAllow: "Allow",
        actionSettings: "Settings",
        actionCancel: "Cancel",
        lockScreenDelayTitle: "5s delay (Lock Screen test)",
        lockScreenDelayHelp: "Turn this on, tap any scenario, and lock your iPhone to see both the notification and Live Activity arrive on the Lock Screen.",
        guidedStoryTitle: "Full guided sequence",
        guidedStoryDescription: "Automatically chains Córdoba stop, +8 min track works delay, Antequera AV platform change, and Granada arrival (every 4.5s).",
        startGuidedStory: "Start guided sequence",
        stopGuidedStory: "Stop guided sequence",
        scenariosSectionTitle: "Live Update & alert scenarios",
        simulateButton: "Simulate",
        simulateIn5sButton: "In 5s",
        quickControlsTitle: "Quick journey controls",
        quickNextStop: "Next stop",
        quickAddDelay: "Delay +8 min",
        quickRemoveDelay: "Clear delay",
        clearAndResetButton: "Clear alerts & reset",
        feedbackLockPhoneNow: "Lock your iPhone now: arriving in 5s",
        feedbackStoryRunning: "Guided sequence running…",
        feedbackHistoryReset: "History and simulation reset"
    )

    private static let fr = AppStrings(
        language: .fr,
        backAccessibility: "Retour",
        ticketTitle: "Votre billet",
        simulationsButton: "Simulations",
        demoTicketTag: "Billet de démonstration",
        demoBadge: "DÉMO",
        notValidForTravel: "Non valable pour voyager",
        fieldTrain: "Train",
        fieldCoach: "Voiture",
        fieldSeat: "Place",
        bookingRefLabel: "Référence",
        enRutaButton: "En route",
        showHistory: "Voir l'historique",
        hideHistory: "Masquer l'historique",
        noAnnouncementsYet: "Aucun avis pour le moment.",
        liveAlertsAccessibility: "Avis en direct",
        bleAuthorizeNearby: "Autorisez les appareils à proximité",
        bleEnableNearby: "Activez le Bluetooth",
        routeTitle: "En route",
        viewTicket: "Voir le billet",
        pauseSimulation: "Mettre en pause",
        repeatSimulation: "Relancer la simulation",
        startSimulation: "Démarrer la simulation accélérée",
        continueSimulation: "Reprendre la simulation",
        zoomToTrain: "Centrer sur le train",
        viewFullRoute: "Voir le trajet",
        onTimeBadge: "À l'heure",
        arrivedAtDestination: "Arrivé à destination",
        nextStopLabel: "Prochain arrêt",
        simulatedTripFinished: "Trajet simulé terminé",
        showRouteStops: "Voir les arrêts",
        hideRouteStops: "Masquer les arrêts",
        routeStopsTitle: "Gares du trajet",
        advanceNextStop: "Avancer au prochain arrêt",
        simulateDelay: "Simuler +8 min",
        clearDelay: "Supprimer le retard",
        reset: "Réinitialiser",
        startLiveUpdate: "Activer Live Update",
        stopLiveUpdate: "Arrêter Live Update",
        openSimulationsFull: "Centre de simulations (Live Update et avis)",
        liveActivityHeaderSubtitle: "AVE Madrid → Granada · Démo",
        notificationDefaultSubtitle: "AVE 02076 · Madrid → Grenade",
        liveActivityActive: "Live Update active",
        liveActivityInactive: "Inactive",
        liveActivityStopped: "Arrêtée",
        liveActivityDisabledInSettings: "Activez Live Activities dans Réglages > TrenLink",
        liveActivityErrorPrefix: "Erreur Live Activity",
        notificationsAuthorized: "Autorisées",
        notificationsPending: "En attente",
        notificationsDisabledInSettings: "Désactivées dans Réglages",
        simulationsNavTitle: "Simulations · Démo",
        closeButton: "Fermer",
        statusPanelTitle: "État Live Update et notifications",
        liveActivityRowTitle: "Live Activity · Dynamic Island",
        notificationsRowTitle: "Notifications système",
        languageRowTitle: "Langue de l'app et des avis",
        actionStart: "Activer",
        actionStop: "Arrêter",
        actionAllow: "Autoriser",
        actionSettings: "Réglages",
        actionCancel: "Annuler",
        lockScreenDelayTitle: "Envoi dans 5 s (écran verrouillé)",
        lockScreenDelayHelp: "Activez-le, touchez un scénario et verrouillez l'iPhone pour voir la notification et la Live Activity sur l'écran verrouillé.",
        guidedStoryTitle: "Séquence guidée complète",
        guidedStoryDescription: "Enchaîne automatiquement arrêt à Cordoue, retard +8 min, changement de voie à Antequera AV et arrivée à Grenade (toutes les 4,5 s).",
        startGuidedStory: "Démarrer la séquence",
        stopGuidedStory: "Arrêter la séquence",
        scenariosSectionTitle: "Scénarios Live Update et avis",
        simulateButton: "Simuler",
        simulateIn5sButton: "Dans 5 s",
        quickControlsTitle: "Contrôles rapides du trajet",
        quickNextStop: "Prochain arrêt",
        quickAddDelay: "Retard +8 min",
        quickRemoveDelay: "Retirer le retard",
        clearAndResetButton: "Effacer et réinitialiser",
        feedbackLockPhoneNow: "Verrouillez l'iPhone maintenant : envoi dans 5 s",
        feedbackStoryRunning: "Séquence automatique en cours…",
        feedbackHistoryReset: "Historique et simulation réinitialisés"
    )

    private static let ca = AppStrings(
        language: .ca,
        backAccessibility: "Enrere",
        ticketTitle: "El teu bitllet",
        simulationsButton: "Simulacions",
        demoTicketTag: "Bitllet de demostració",
        demoBadge: "DEMO",
        notValidForTravel: "Sense validesa per viatjar",
        fieldTrain: "Tren",
        fieldCoach: "Cotxe",
        fieldSeat: "Plaça",
        bookingRefLabel: "Localitzador",
        enRutaButton: "En ruta",
        showHistory: "Veure historial d'avisos",
        hideHistory: "Ocultar historial",
        noAnnouncementsYet: "Encara no hi ha avisos.",
        liveAlertsAccessibility: "Avisos en directe",
        bleAuthorizeNearby: "Autoritza els dispositius propers",
        bleEnableNearby: "Activa els dispositius propers",
        routeTitle: "En ruta",
        viewTicket: "Veure bitllet",
        pauseSimulation: "Pausar simulació",
        repeatSimulation: "Repetir simulació accelerada",
        startSimulation: "Iniciar simulació accelerada",
        continueSimulation: "Continuar simulació accelerada",
        zoomToTrain: "Apropar al tren",
        viewFullRoute: "Veure trajecte",
        onTimeBadge: "Puntual",
        arrivedAtDestination: "Arribada a destinació",
        nextStopLabel: "Pròxima parada",
        simulatedTripFinished: "Viatge simulat finalitzat",
        showRouteStops: "Veure ruta",
        hideRouteStops: "Ocultar ruta",
        routeStopsTitle: "Parades del trajecte",
        advanceNextStop: "Avançar a la pròxima parada",
        simulateDelay: "Simular +8 min",
        clearDelay: "Treure retard",
        reset: "Reiniciar",
        startLiveUpdate: "Activar Live Update",
        stopLiveUpdate: "Aturar Live Update",
        openSimulationsFull: "Centre de simulacions (Live Update i avisos)",
        liveActivityHeaderSubtitle: "AVE Madrid → Granada · Demostració",
        notificationDefaultSubtitle: "AVE 02076 · Madrid → Granada",
        liveActivityActive: "Live Update activa",
        liveActivityInactive: "Inactiva",
        liveActivityStopped: "Aturada",
        liveActivityDisabledInSettings: "Activa Live Activities a Configuració > TrenLink",
        liveActivityErrorPrefix: "Error Live Activity",
        notificationsAuthorized: "Autoritzades",
        notificationsPending: "Pendent",
        notificationsDisabledInSettings: "Desactivades a Configuració",
        simulationsNavTitle: "Simulacions · Demo",
        closeButton: "Tancar",
        statusPanelTitle: "Estat de Live Update i notificacions",
        liveActivityRowTitle: "Live Activity · Dynamic Island",
        notificationsRowTitle: "Notificacions del sistema",
        languageRowTitle: "Idioma d'avisos",
        actionStart: "Activar",
        actionStop: "Aturar",
        actionAllow: "Permetre",
        actionSettings: "Configuració",
        actionCancel: "Cancel·lar",
        lockScreenDelayTitle: "Lliurament en 5 s (pantalla bloquejada)",
        lockScreenDelayHelp: "Activa-ho, prem qualsevol escenari i bloqueja l'iPhone per veure l'avís i la Live Activity a la pantalla bloquejada.",
        guidedStoryTitle: "Seqüència guiada completa",
        guidedStoryDescription: "Encadena automàticament parada a Còrdova, retard +8 min per obres, canvi de via a Antequera AV i arribada a Granada (cada 4,5 s).",
        startGuidedStory: "Iniciar seqüència automàtica",
        stopGuidedStory: "Aturar seqüència automàtica",
        scenariosSectionTitle: "Escenaris de Live Update i avisos",
        simulateButton: "Simular",
        simulateIn5sButton: "En 5 s",
        quickControlsTitle: "Controls ràpids del trajecte",
        quickNextStop: "Pròxima parada",
        quickAddDelay: "Retard +8 min",
        quickRemoveDelay: "Treure retard",
        clearAndResetButton: "Netejar avisos i reiniciar",
        feedbackLockPhoneNow: "Bloqueja l'iPhone ara: arribarà en 5 s",
        feedbackStoryRunning: "Seqüència automàtica en curs…",
        feedbackHistoryReset: "Historial i simulació reiniciats"
    )

    private static let eu = AppStrings(
        language: .eu,
        backAccessibility: "Itzuli",
        ticketTitle: "Zure txartela",
        simulationsButton: "Simulazioak",
        demoTicketTag: "Demo txartela",
        demoBadge: "DEMO",
        notValidForTravel: "Ez du bidaiatzeko balio",
        fieldTrain: "Trena",
        fieldCoach: "Bagoia",
        fieldSeat: "Eserlekua",
        bookingRefLabel: "Erreferentzia",
        enRutaButton: "Bidean",
        showHistory: "Ikusi abisuen historia",
        hideHistory: "Ezkutatu historia",
        noAnnouncementsYet: "Oraindik ez dago abisurik.",
        liveAlertsAccessibility: "Zuzeneko abisuak",
        bleAuthorizeNearby: "Baimendu inguruko gailuak",
        bleEnableNearby: "Aktibatu Bluetootha",
        routeTitle: "Bidean",
        viewTicket: "Ikusi txartela",
        pauseSimulation: "Pausatu simulazioa",
        repeatSimulation: "Errepikatu simulazio azkarra",
        startSimulation: "Hasi simulazio azkarra",
        continueSimulation: "Jarraitu simulazio azkarra",
        zoomToTrain: "Gerturatu trenera",
        viewFullRoute: "Ikusi ibilbide osoa",
        onTimeBadge: "Garaiz",
        arrivedAtDestination: "Helmugara iritsita",
        nextStopLabel: "Hurrengo geltokia",
        simulatedTripFinished: "Simulatutako bidaia amaitu da",
        showRouteStops: "Ikusi geltokiak",
        hideRouteStops: "Ezkutatu geltokiak",
        routeStopsTitle: "Ibilbideko geltokiak",
        advanceNextStop: "Joan hurrengo geltokira",
        simulateDelay: "Simulatu +8 min",
        clearDelay: "Kendu atzerapena",
        reset: "Berrabiarazi",
        startLiveUpdate: "Aktibatu Live Update",
        stopLiveUpdate: "Gelditu Live Update",
        openSimulationsFull: "Simulazio zentroa (Live Update eta abisuak)",
        liveActivityHeaderSubtitle: "AVE Madrid → Granada · Demoa",
        notificationDefaultSubtitle: "AVE 02076 · Madril → Granada",
        liveActivityActive: "Live Update aktibo",
        liveActivityInactive: "Inaktibo",
        liveActivityStopped: "Geldituta",
        liveActivityDisabledInSettings: "Aktibatu Live Activities Ezarpenak > TrenLink atalean",
        liveActivityErrorPrefix: "Live Activity errorea",
        notificationsAuthorized: "Baimenduta",
        notificationsPending: "Zain",
        notificationsDisabledInSettings: "Desaktibatuta Ezarpenetan",
        simulationsNavTitle: "Simulazioak · Demo",
        closeButton: "Itxi",
        statusPanelTitle: "Live Update eta jakinarazpenen egoera",
        liveActivityRowTitle: "Live Activity · Dynamic Island",
        notificationsRowTitle: "Sistemako jakinarazpenak",
        languageRowTitle: "Abisuen hizkuntza",
        actionStart: "Aktibatu",
        actionStop: "Gelditu",
        actionAllow: "Baimendu",
        actionSettings: "Ezarpenak",
        actionCancel: "Utzi",
        lockScreenDelayTitle: "5 s-ko entrega (pantaila blokeatuta)",
        lockScreenDelayHelp: "Aktibatu, sakatu eszenatoki bat eta blokeatu iPhonea pantaila blokeatuan abisua eta Live Activity ikusteko.",
        guidedStoryTitle: "Sekuentzia gidatu osoa",
        guidedStoryDescription: "Automatikoki kateatzen ditu Kordobako geltokia, +8 min-ko atzerapena, Antequera AV trenbide-aldaketa eta Granadara iristea (4,5 s-ro).",
        startGuidedStory: "Hasi sekuentzia automatikoa",
        stopGuidedStory: "Gelditu sekuentzia automatikoa",
        scenariosSectionTitle: "Live Update eta abisu eszenatokiak",
        simulateButton: "Simulatu",
        simulateIn5sButton: "5 s barru",
        quickControlsTitle: "Ibilbideko kontrol azkarrak",
        quickNextStop: "Hurrengo geltokia",
        quickAddDelay: "+8 min atzerapena",
        quickRemoveDelay: "Kendu atzerapena",
        clearAndResetButton: "Garbitu abisuak eta berrabiarazi",
        feedbackLockPhoneNow: "Blokeatu iPhonea orain: 5 s barru iritsiko da",
        feedbackStoryRunning: "Sekuentzia automatikoa martxan…",
        feedbackHistoryReset: "Historia eta simulazioa berrabiarazi dira"
    )

    private static let gl = AppStrings(
        language: .gl,
        backAccessibility: "Volver",
        ticketTitle: "O teu billete",
        simulationsButton: "Simulacións",
        demoTicketTag: "Billete de demostración",
        demoBadge: "DEMO",
        notValidForTravel: "Sen validez para viaxar",
        fieldTrain: "Tren",
        fieldCoach: "Coche",
        fieldSeat: "Praza",
        bookingRefLabel: "Localizador",
        enRutaButton: "En ruta",
        showHistory: "Ver historial de avisos",
        hideHistory: "Ocultar historial",
        noAnnouncementsYet: "Aínda non hai avisos.",
        liveAlertsAccessibility: "Avisos en directo",
        bleAuthorizeNearby: "Autoriza os dispositivos próximos",
        bleEnableNearby: "Activa os dispositivos próximos",
        routeTitle: "En ruta",
        viewTicket: "Ver billete",
        pauseSimulation: "Pausar simulación",
        repeatSimulation: "Repetir simulación acelerada",
        startSimulation: "Iniciar simulación acelerada",
        continueSimulation: "Continuar simulación acelerada",
        zoomToTrain: "Achegar ao tren",
        viewFullRoute: "Ver traxecto",
        onTimeBadge: "En hora",
        arrivedAtDestination: "Chegada a destino",
        nextStopLabel: "Próxima parada",
        simulatedTripFinished: "Viaxe simulada rematada",
        showRouteStops: "Ver ruta",
        hideRouteStops: "Ocultar ruta",
        routeStopsTitle: "Paradas do traxecto",
        advanceNextStop: "Avanzar á próxima parada",
        simulateDelay: "Simular +8 min",
        clearDelay: "Quitar atraso",
        reset: "Reiniciar",
        startLiveUpdate: "Activar Live Update",
        stopLiveUpdate: "Deter Live Update",
        openSimulationsFull: "Centro de simulacións (Live Update e avisos)",
        liveActivityHeaderSubtitle: "AVE Madrid → Granada · Demo",
        notificationDefaultSubtitle: "AVE 02076 · Madrid → Granada",
        liveActivityActive: "Live Update activa",
        liveActivityInactive: "Inactiva",
        liveActivityStopped: "Detida",
        liveActivityDisabledInSettings: "Activa Live Activities en Axustes > TrenLink",
        liveActivityErrorPrefix: "Erro Live Activity",
        notificationsAuthorized: "Autorizadas",
        notificationsPending: "Pendente",
        notificationsDisabledInSettings: "Desactivadas en Axustes",
        simulationsNavTitle: "Simulacións · Demo",
        closeButton: "Pechar",
        statusPanelTitle: "Estado de Live Update e notificacións",
        liveActivityRowTitle: "Live Activity · Dynamic Island",
        notificationsRowTitle: "Notificacións do sistema",
        languageRowTitle: "Idioma de avisos",
        actionStart: "Activar",
        actionStop: "Deter",
        actionAllow: "Permitir",
        actionSettings: "Axustes",
        actionCancel: "Cancelar",
        lockScreenDelayTitle: "Entrega en 5 s (pantalla bloqueada)",
        lockScreenDelayHelp: "Actívao, preme un escenario e bloquea o iPhone para ver o aviso e a Live Activity na pantalla bloqueada.",
        guidedStoryTitle: "Secuencia guiada completa",
        guidedStoryDescription: "Encadea automaticamente parada en Córdoba, atraso +8 min por obras, cambio de vía en Antequera AV e chegada a Granada (cada 4,5 s).",
        startGuidedStory: "Iniciar secuencia automática",
        stopGuidedStory: "Deter secuencia automática",
        scenariosSectionTitle: "Escenarios de Live Update e avisos",
        simulateButton: "Simular",
        simulateIn5sButton: "En 5 s",
        quickControlsTitle: "Controis rápidos do traxecto",
        quickNextStop: "Próxima parada",
        quickAddDelay: "Atraso +8 min",
        quickRemoveDelay: "Quitar atraso",
        clearAndResetButton: "Limpar avisos e reiniciar",
        feedbackLockPhoneNow: "Bloquea o iPhone agora: chegará en 5 s",
        feedbackStoryRunning: "Secuencia automática en curso…",
        feedbackHistoryReset: "Historial e simulación reiniciados"
    )
}

public extension PALanguage {
    var strings: AppStrings {
        AppStrings.forLanguage(self)
    }
}
