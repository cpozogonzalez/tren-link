import Foundation

/// Centralized 3-language UI, Live Activity, Train Status, and Notification strings
/// aligned 1:1 with `android/enruta/EnRutaStrings.kt` (`es`, `gl`, `ja`).
public struct AppStrings: Sendable {
    public let language: PALanguage

    // MARK: - Ticket Screen
    public let backAccessibility: String
    public let backToTicketAccessibility: String
    public let ticketTitle: String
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

    // MARK: - Live Activity & Notifications
    public let liveActivityHeaderSubtitle: String
    public let notificationDefaultSubtitle: String
    public let liveActivityActive: String
    public let liveActivityInactive: String
    public let liveActivityStopped: String
    public let liveActivityDisabledInSettings: String
    public let liveActivityErrorPrefix: String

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

    // MARK: - Language Tables

    private static let es = AppStrings(
        language: .es,
        backAccessibility: "Volver",
        backToTicketAccessibility: "Volver al billete",
        ticketTitle: "Tu billete",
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
        liveActivityHeaderSubtitle: "AVE Madrid → Granada · Demo",
        notificationDefaultSubtitle: "Madrid → Granada · Demo",
        liveActivityActive: "Live Update activa",
        liveActivityInactive: "Inactiva",
        liveActivityStopped: "Detenida",
        liveActivityDisabledInSettings: "Activa Live Activities en Ajustes > TrenLink",
        liveActivityErrorPrefix: "Error Live Activity"
    )

    private static let gl = AppStrings(
        language: .gl,
        backAccessibility: "Volver",
        backToTicketAccessibility: "Volver ao billete",
        ticketTitle: "O teu billete",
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
        liveActivityHeaderSubtitle: "AVE Madrid → Granada · Demo",
        notificationDefaultSubtitle: "Madrid → Granada · Demo",
        liveActivityActive: "Live Update activa",
        liveActivityInactive: "Inactiva",
        liveActivityStopped: "Detida",
        liveActivityDisabledInSettings: "Activa Live Activities en Axustes > TrenLink",
        liveActivityErrorPrefix: "Erro Live Activity"
    )

    private static let ja = AppStrings(
        language: .ja,
        backAccessibility: "戻る",
        backToTicketAccessibility: "乗車券に戻る",
        ticketTitle: "乗車券",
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
        liveActivityHeaderSubtitle: "AVE マドリード → グラナダ · デモ",
        notificationDefaultSubtitle: "マドリード → グラナダ · デモ",
        liveActivityActive: "ライブ通知 有効",
        liveActivityInactive: "待機中",
        liveActivityStopped: "停止中",
        liveActivityDisabledInSettings: "設定 > TrenLink でライブアクティビティを有効にしてください",
        liveActivityErrorPrefix: "ライブアクティビティ エラー"
    )
}

public extension PALanguage {
    var strings: AppStrings {
        AppStrings.forLanguage(self)
    }
}
