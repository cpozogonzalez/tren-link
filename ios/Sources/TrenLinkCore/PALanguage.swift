import Foundation

/// Exact 6-language enumeration matching `android/shared/es/trenlink/pa/Protocol.kt`
/// (`es`, `en`, `fr`, `ca`, `eu`, `gl`).
public enum PALanguage: String, Codable, Sendable, CaseIterable, Identifiable {
    case es
    case en
    case fr
    case ca
    case eu
    case gl

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .es: return "Español"
        case .en: return "English"
        case .fr: return "Français"
        case .ca: return "Català"
        case .eu: return "Euskara"
        case .gl: return "Galego"
        }
    }

    /// Title used in `MZA Cercanías` (`Protocol.kt` `titles`).
    public var cercaniasTitle: String {
        switch self {
        case .es: return "Megafonía"
        case .en: return "Announcements"
        case .fr: return "Annonces"
        case .ca: return "Megafonia"
        case .eu: return "Megafonia"
        case .gl: return "Megafonía"
        }
    }

    /// Title used in `MZA · En ruta` (`Announcements.kt` `alertTitles`).
    public var enRutaAlertTitle: String {
        switch self {
        case .es: return "Avisos"
        case .en: return "Alerts"
        case .fr: return "Avis"
        case .ca: return "Avisos"
        case .eu: return "Abisuak"
        case .gl: return "Avisos"
        }
    }

    public static func fromDeviceLocale(_ locale: Locale = .current) -> PALanguage {
        let code = locale.language.languageCode?.identifier ?? "es"
        return PALanguage(rawValue: code) ?? .es
    }
}
