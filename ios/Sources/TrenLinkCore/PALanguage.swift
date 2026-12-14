import Foundation

/// Exact 3-language enumeration matching `android/shared/es/trenlink/pa/Protocol.kt`
/// (`es`, `gl`, `ja`).
public enum PALanguage: String, Codable, Sendable, CaseIterable, Identifiable {
    case es
    case gl
    case ja

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .es: return "Español"
        case .gl: return "Galego"
        case .ja: return "日本語"
        }
    }

    /// Title used in `MZA · En ruta` (`Announcements.kt` `alertTitles`).
    public var enRutaAlertTitle: String {
        switch self {
        case .es: return "Avisos"
        case .gl: return "Avisos"
        case .ja: return "お知らせ"
        }
    }

    public static func fromDeviceLocale(_ locale: Locale = .current) -> PALanguage {
        let code = locale.language.languageCode?.identifier ?? "es"
        return PALanguage(rawValue: code) ?? .es
    }
}
