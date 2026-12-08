import SwiftUI

/// Tema elegido por la persona. Se guarda como texto en `AppTheme.storageKey`.
enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storageKey = "appearance.theme"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Sistema"
        case .light: "Claro"
        case .dark: "Oscuro"
        }
    }

    /// `nil` deja que decida el sistema.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    /// Un valor guardado desconocido se trata como Sistema.
    init(storedValue: String) {
        self = AppTheme(rawValue: storedValue) ?? .system
    }
}
