import Foundation

/// Centralized 3-language UI, Live Activity, Train Status, and Notification strings
/// aligned 1:1 with `android/enruta/EnRutaStrings.kt` (`es`, `gl`, `ja`).
public struct AppStrings: Sendable {
    public let language: PALanguage

    // MARK: - Ticket Screen
    public let backAccessibility: String
    public let backToTicketAccessibility: String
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

    // MARK: - Announcements, Train Status & BLE
    public let showHistory: String
    public let hideHistory: String
    public let noAnnouncementsYet: String
    public let liveAlertsAccessibility: String
    public let bleSignalDetectedAccessibility: String
    public let bleNoSignalAccessibility: String
    public let enableNotifHintIOS: String
    public let bleAuthorizeNearby: String
    public let bleEnableNearby: String
    public let liveStatusPrefix: String
    public let stoppedByNoticeLabel: String
    public let flagTunnel: String
    public let flagInTunnel: String
    public let flagTsrShort: String
    public let flagTsrLong: String
    public let flagDoorsOpen: String
    public let trainStatusAlertTitle: String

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
    public let arrivalAtLabel: String
    public let minToNextLabel: String
    public let minToDestLabel: String
    public let simulatedTripFinished: String
    public let speedPrefix: String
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
    public let liveTelemetrySectionTitle: String
    public let liveTelemetrySectionHelp: String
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
        case .gl: return gl
        case .ja: return ja
        }
    }

    // MARK: - Localized Domain Formatters

    public func trainStateLabel(_ state: TrainState) -> String {
        switch (language, state) {
        case (.es, .enMarcha): return "En marcha"
        case (.es, .parado): return "Parado"
        case (.es, .detenidoIncidencia): return "Detenido por incidencia"
        case (.es, .llegando): return "Llegando a estación"
        case (.es, .enEstacion): return "En estación"
        case (.es, .retrasado): return "Circulando con retraso"

        case (.gl, .enMarcha): return "En marcha"
        case (.gl, .parado): return "Parado"
        case (.gl, .detenidoIncidencia): return "Detido por incidencia"
        case (.gl, .llegando): return "Chegando á estación"
        case (.gl, .enEstacion): return "Na estación"
        case (.gl, .retrasado): return "Circulando con atraso"

        case (.ja, .enMarcha): return "走行中"
        case (.ja, .parado): return "停車中"
        case (.ja, .detenidoIncidencia): return "トラブルにより停車中"
        case (.ja, .llegando): return "まもなく停車"
        case (.ja, .enEstacion): return "駅に停車中"
        case (.ja, .retrasado): return "遅延して走行中"
        }
    }

    public func liveStatusBannerLabel(_ banner: AVELiveStatusBanner) -> String {
        switch banner {
        case .trainState(let state):
            return trainStateLabel(state)
        case .stoppedByConductor:
            return stoppedByNoticeLabel
        case .running:
            return trainStateLabel(.enMarcha)
        }
    }

    public func liveStatusHeader(state: TrainState) -> String {
        "\(liveStatusPrefix) · \(trainStateLabel(state))"
    }

    public func trainStatusTags(_ status: TrainStatus) -> String {
        var tags: [String] = ["\(status.speedKmh) km/h"]
        if status.delayMinutes > 0 {
            tags.append(delayBadge(minutes: status.delayMinutes))
        }
        if status.inTunnel {
            tags.append(flagTunnel)
        }
        if status.hasSpeedRestriction {
            tags.append(flagTsrShort)
        }
        if status.doorsOpen {
            tags.append(flagDoorsOpen)
        }
        return tags.joined(separator: " · ")
    }

    public func trainStatusFlags(_ status: TrainStatus) -> String? {
        var flags: [String] = []
        if status.inTunnel {
            flags.append(flagTunnel)
        }
        if status.hasSpeedRestriction {
            flags.append(flagTsrShort)
        }
        if status.doorsOpen {
            flags.append(flagDoorsOpen)
        }
        return flags.isEmpty ? nil : flags.joined(separator: " · ")
    }

    public func trainStatusNotificationDetail(_ status: TrainStatus) -> String {
        var parts: [String] = ["\(trainStateLabel(status.state)) · \(status.speedKmh) km/h"]
        if status.delayMinutes > 0 {
            parts.append(delayBadge(minutes: status.delayMinutes))
        }
        if status.inTunnel {
            parts.append(flagInTunnel)
        }
        if status.hasSpeedRestriction {
            parts.append(flagTsrLong)
        }
        return parts.joined(separator: " · ")
    }

    public func simulationsCountdownShort(seconds: Int) -> String {
        switch language {
        case .es, .gl: return "En \(seconds) s"
        case .ja: return "\(seconds)秒後"
        }
    }

    public func openSimulationsCountdown(seconds: Int) -> String {
        switch language {
        case .es: return "Simulación en \(seconds) s · Abrir panel"
        case .gl: return "Simulación en \(seconds) s · Abrir"
        case .ja: return "\(seconds)秒後に送信 · パネルを開く"
        }
    }

    public func delayBadge(minutes: Int) -> String {
        switch language {
        case .es, .gl: return "+\(minutes) min"
        case .ja: return "+\(minutes)分"
        }
    }

    public func compactMinutes(_ minutes: Int) -> String {
        switch language {
        case .es, .gl: return "\(minutes) min"
        case .ja: return "\(minutes)分"
        }
    }

    public func arrivalAt(time: String) -> String {
        "\(arrivalAtLabel) \(time)"
    }

    public func etaSummary(toNext: Int, toDestination: Int) -> String {
        "\(toNext) \(minToNextLabel) · \(toDestination) \(minToDestLabel)"
    }

    public func speedLabel(kmh: Int, liveStatus: String? = nil) -> String {
        let base = "\(speedPrefix) · \(kmh) km/h"
        if let liveStatus, !liveStatus.isEmpty {
            return "\(base) · \(liveStatus)"
        }
        return base
    }

    public func liveActivitySummary(minutesToNext: Int, stopName: String, arrivalTime: String) -> String {
        switch language {
        case .es:
            return "\(minutesToNext) min a \(stopName) · Llegada \(arrivalTime)"
        case .gl:
            return "\(minutesToNext) min a \(stopName) · Chegada \(arrivalTime)"
        case .ja:
            return "\(stopName)まで\(minutesToNext)分 · 到着 \(arrivalTime)"
        }
    }

    public func notificationTitle(language: PALanguage) -> String {
        "AVE 02076 · \(language.enRutaAlertTitle)"
    }

    public func sendingCountdownBanner(seconds: Int) -> String {
        switch language {
        case .es: return "Enviando en \(seconds) s · Bloquea el iPhone"
        case .gl: return "Enviando en \(seconds) s · Bloquea o iPhone"
        case .ja: return "\(seconds)秒後に送信 · iPhoneをロックしてください"
        }
    }

    public func guidedStoryBadge(count: Int) -> String {
        switch language {
        case .es, .gl: return "\(count) hitos"
        case .ja: return "\(count)件"
        }
    }

    public func guidedStoryStep(current: Int, total: Int, title: String) -> String {
        switch language {
        case .es: return "Hito \(current)/\(total) · \(title)"
        case .gl: return "Fito \(current)/\(total) · \(title)"
        case .ja: return "ステップ \(current)/\(total) · \(title)"
        }
    }

    public func feedbackDeliveredLockScreen(title: String) -> String {
        switch language {
        case .es: return "Entregado en pantalla bloqueada: \(title)"
        case .gl: return "Entregado na pantalla bloqueada: \(title)"
        case .ja: return "ロック画面に配信しました: \(title)"
        }
    }

    public func feedbackSent(title: String, frames: Int) -> String {
        switch language {
        case .es: return "Enviado: \(title) (\(frames) tramas BLE v2)"
        case .gl: return "Enviado: \(title) (\(frames) tramas BLE v2)"
        case .ja: return "送信完了: \(title) (BLE v2・\(frames)フレーム)"
        }
    }

    public func feedbackTrainStatusSent(status: TrainStatus) -> String {
        let label = trainStateLabel(status.state)
        switch language {
        case .es: return "Estado emitido: \(label) (\(status.speedKmh) km/h · BLE TL0205)"
        case .gl: return "Estado emitido: \(label) (\(status.speedKmh) km/h · BLE TL0205)"
        case .ja: return "列車状態を発信: \(label) (\(status.speedKmh) km/h · BLE TL0205)"
        }
    }

    public func feedbackStoryStep(current: Int, total: Int, title: String) -> String {
        switch language {
        case .es: return "Hito \(current)/\(total): \(title)"
        case .gl: return "Fito \(current)/\(total): \(title)"
        case .ja: return "ステップ \(current)/\(total): \(title)"
        }
    }

    public func feedbackStoryFinished(count: Int) -> String {
        switch language {
        case .es: return "Secuencia completa finalizada (\(count) avisos)"
        case .gl: return "Secuencia completa rematada (\(count) avisos)"
        case .ja: return "ガイドシーケンス完了（\(count)件）"
        }
    }

    // MARK: - Language Tables

    private static let es = AppStrings(
        language: .es,
        backAccessibility: "Volver",
        backToTicketAccessibility: "Volver al billete",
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
        bleSignalDetectedAccessibility: "Señal BLE detectada",
        bleNoSignalAccessibility: "Sin señal BLE",
        enableNotifHintIOS: "Activa las notificaciones de TrenLink en Ajustes de iOS.",
        bleAuthorizeNearby: "Autoriza los dispositivos cercanos",
        bleEnableNearby: "Activa los dispositivos cercanos",
        liveStatusPrefix: "Estado en directo",
        stoppedByNoticeLabel: "Detenido · Aviso del interventor",
        flagTunnel: "Túnel",
        flagInTunnel: "En túnel",
        flagTsrShort: "Limitación",
        flagTsrLong: "Limitación de velocidad",
        flagDoorsOpen: "Puertas abiertas",
        trainStatusAlertTitle: "AVE 02076 · Estado del tren",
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
        arrivalAtLabel: "Llegada a las",
        minToNextLabel: "min a próxima parada",
        minToDestLabel: "min a destino",
        simulatedTripFinished: "Viaje simulado finalizado",
        speedPrefix: "Velocidad",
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
        notificationDefaultSubtitle: "Madrid → Granada · Demo",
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
        languageRowTitle: "Idioma",
        actionStart: "Activar",
        actionStop: "Detener",
        actionAllow: "Permitir",
        actionSettings: "Ajustes",
        actionCancel: "Cancelar",
        lockScreenDelayTitle: "Entrega en 5 s (pantalla bloqueada)",
        lockScreenDelayHelp: "Actívalo, pulsa un escenario o estado y bloquea el iPhone para verlo en la pantalla bloqueada.",
        guidedStoryTitle: "Secuencia guiada completa",
        guidedStoryDescription: "Encadena automáticamente parada en Córdoba, retraso +8 min por obras, cambio de vía en Antequera AV y llegada a Granada (cada 4,5 s).",
        startGuidedStory: "Iniciar secuencia automática",
        stopGuidedStory: "Detener secuencia automática",
        liveTelemetrySectionTitle: "Estado del tren en directo (BLE TL0205)",
        liveTelemetrySectionHelp: "Emite una trama binaria TL0205 (CRC16-CCITT) para actualizar estación, velocidad, limitación y alertas de parada en vivo.",
        scenariosSectionTitle: "Escenarios de Live Update y megafonía",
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

    private static let gl = AppStrings(
        language: .gl,
        backAccessibility: "Volver",
        backToTicketAccessibility: "Volver ao billete",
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
        bleSignalDetectedAccessibility: "Sinal BLE detectada",
        bleNoSignalAccessibility: "Sen sinal BLE",
        enableNotifHintIOS: "Activa as notificacións de TrenLink nos Axustes de iOS.",
        bleAuthorizeNearby: "Autoriza os dispositivos próximos",
        bleEnableNearby: "Activa os dispositivos próximos",
        liveStatusPrefix: "Estado en directo",
        stoppedByNoticeLabel: "Detido · Aviso do interventor",
        flagTunnel: "Túnel",
        flagInTunnel: "En túnel",
        flagTsrShort: "Limitación",
        flagTsrLong: "Limitación de velocidade",
        flagDoorsOpen: "Portas abertas",
        trainStatusAlertTitle: "AVE 02076 · Estado do tren",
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
        arrivalAtLabel: "Chegada ás",
        minToNextLabel: "min á próxima parada",
        minToDestLabel: "min ao destino",
        simulatedTripFinished: "Viaxe simulada finalizada",
        speedPrefix: "Velocidade",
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
        notificationDefaultSubtitle: "Madrid → Granada · Demo",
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
        languageRowTitle: "Idioma",
        actionStart: "Activar",
        actionStop: "Deter",
        actionAllow: "Permitir",
        actionSettings: "Axustes",
        actionCancel: "Cancelar",
        lockScreenDelayTitle: "Entrega en 5 s (pantalla bloqueada)",
        lockScreenDelayHelp: "Actívao, preme un escenario ou estado e bloquea o iPhone para velo na pantalla bloqueada.",
        guidedStoryTitle: "Secuencia guiada completa",
        guidedStoryDescription: "Encadea automaticamente parada en Córdoba, atraso +8 min por obras, cambio de vía en Antequera AV e chegada a Granada (cada 4,5 s).",
        startGuidedStory: "Iniciar secuencia automática",
        stopGuidedStory: "Deter secuencia automática",
        liveTelemetrySectionTitle: "Estado do tren en directo (BLE TL0205)",
        liveTelemetrySectionHelp: "Emite unha trama binaria TL0205 (CRC16-CCITT) para actualizar estación, velocidade, limitación e alertas de parada en vivo.",
        scenariosSectionTitle: "Escenarios de Live Update e megafonía",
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

    private static let ja = AppStrings(
        language: .ja,
        backAccessibility: "戻る",
        backToTicketAccessibility: "乗車券に戻る",
        ticketTitle: "乗車券",
        simulationsButton: "シミュレーション",
        demoTicketTag: "デモ乗車券",
        demoBadge: "DEMO",
        notValidForTravel: "実際の乗車には使用できません",
        fieldTrain: "列車",
        fieldCoach: "号車",
        fieldSeat: "座席",
        bookingRefLabel: "予約番号",
        enRutaButton: "運行状況",
        showHistory: "お知らせ履歴を見る",
        hideHistory: "履歴を隠す",
        noAnnouncementsYet: "お知らせはまだありません。",
        liveAlertsAccessibility: "ライブお知らせ",
        bleSignalDetectedAccessibility: "BLE信号を検出中",
        bleNoSignalAccessibility: "BLE信号なし",
        enableNotifHintIOS: "iOSの設定でTrenLinkの通知を有効にしてください。",
        bleAuthorizeNearby: "Bluetoothアクセスを許可してください",
        bleEnableNearby: "Bluetoothをオンにしてください",
        liveStatusPrefix: "リアルタイム状況",
        stoppedByNoticeLabel: "停車中 · 車掌からのお知らせ",
        flagTunnel: "トンネル",
        flagInTunnel: "トンネル内",
        flagTsrShort: "速度制限",
        flagTsrLong: "速度制限区間",
        flagDoorsOpen: "ドア開放中",
        trainStatusAlertTitle: "AVE 02076 · 列車状況",
        routeTitle: "運行状況",
        viewTicket: "乗車券を見る",
        pauseSimulation: "シミュレーション一時停止",
        repeatSimulation: "シミュレーションを再開",
        startSimulation: "高速シミュレーション開始",
        continueSimulation: "シミュレーションを続行",
        zoomToTrain: "列車にズーム",
        viewFullRoute: "全区間を見る",
        onTimeBadge: "定刻",
        arrivedAtDestination: "終点到着",
        nextStopLabel: "次の停車駅",
        arrivalAtLabel: "到着予定",
        minToNextLabel: "分（次の駅）",
        minToDestLabel: "分（終点）",
        simulatedTripFinished: "シミュレーション終了",
        speedPrefix: "速度",
        showRouteStops: "停車駅を見る",
        hideRouteStops: "停車駅を隠す",
        routeStopsTitle: "停車駅一覧",
        advanceNextStop: "次の停車駅へ進む",
        simulateDelay: "+8分遅延をシミュレート",
        clearDelay: "遅延を解除",
        reset: "リセット",
        startLiveUpdate: "ライブ通知をオン",
        stopLiveUpdate: "ライブ通知をオフ",
        openSimulationsFull: "シミュレーションセンター（ライブ通知・お知らせ）",
        liveActivityHeaderSubtitle: "AVE マドリード → グラナダ · デモ",
        notificationDefaultSubtitle: "マドリード → グラナダ · デモ",
        liveActivityActive: "ライブ通知 有効",
        liveActivityInactive: "待機中",
        liveActivityStopped: "停止中",
        liveActivityDisabledInSettings: "設定 > TrenLink でライブアクティビティを有効にしてください",
        liveActivityErrorPrefix: "ライブアクティビティ エラー",
        notificationsAuthorized: "許可済み",
        notificationsPending: "未設定",
        notificationsDisabledInSettings: "設定で無効になっています",
        simulationsNavTitle: "シミュレーション · デモ",
        closeButton: "閉じる",
        statusPanelTitle: "ライブ通知とシステム通知の状態",
        liveActivityRowTitle: "Live Activity · Dynamic Island",
        notificationsRowTitle: "システム通知",
        languageRowTitle: "言語",
        actionStart: "有効化",
        actionStop: "停止",
        actionAllow: "許可する",
        actionSettings: "設定を開く",
        actionCancel: "キャンセル",
        lockScreenDelayTitle: "5秒後に送信（ロック画面テスト）",
        lockScreenDelayHelp: "オンにしてシナリオや列車状態を選び、すぐにiPhoneをロックするとロック画面で通知とライブ通知を確認できます。",
        guidedStoryTitle: "自動ガイドデモ",
        guidedStoryDescription: "コルドバ到着前、工事による+8分遅延、アンテケーラAV番線変更、グラナダ到着を4.5秒ごとに自動再生します。",
        startGuidedStory: "自動シーケンスを開始",
        stopGuidedStory: "自動シーケンスを停止",
        liveTelemetrySectionTitle: "リアルタイム列車テレメトリ (BLE TL0205)",
        liveTelemetrySectionHelp: "TL0205バイナリフレーム（CRC16-CCITT検証）を送信し、次駅・速度・速度制限・停車通知を即時反映します。",
        scenariosSectionTitle: "ライブ通知・車内放送シナリオ",
        simulateButton: "実行",
        simulateIn5sButton: "5秒後",
        quickControlsTitle: "クイック運行コントロール",
        quickNextStop: "次の停車駅へ",
        quickAddDelay: "+8分遅延",
        quickRemoveDelay: "遅延解除",
        clearAndResetButton: "履歴を消去してリセット",
        feedbackLockPhoneNow: "今すぐiPhoneをロックしてください：5秒後に届きます",
        feedbackStoryRunning: "自動シーケンス実行中…",
        feedbackHistoryReset: "履歴とシミュレーションをリセットしました"
    )
}

public extension PALanguage {
    var strings: AppStrings {
        AppStrings.forLanguage(self)
    }
}
