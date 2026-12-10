import SwiftUI
import UIKit

/// Tema elegido por la persona. Se guarda como texto en `AppTheme.storageKey`.
enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storageKey = "appearance.theme"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: String(localized: "Sistema")
        case .light: String(localized: "Claro")
        case .dark: String(localized: "Oscuro")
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

    /// Aplica el tema a todas las ventanas de la app con un solo cruce de disolución. Así la hoja de
    /// Ajustes y la pantalla de fondo cambian juntas (con `preferredColorScheme` en cada vista, la hoja
    /// cambiaba de golpe y el fondo después).
    @MainActor
    static func apply(_ theme: AppTheme, animated: Bool) {
        let style: UIUserInterfaceStyle = switch theme {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        for window in windows where window.overrideUserInterfaceStyle != style {
            if animated {
                UIView.transition(with: window, duration: 0.28, options: [.transitionCrossDissolve, .allowUserInteraction]) {
                    window.overrideUserInterfaceStyle = style
                }
            } else {
                window.overrideUserInterfaceStyle = style
            }
        }
    }
}
