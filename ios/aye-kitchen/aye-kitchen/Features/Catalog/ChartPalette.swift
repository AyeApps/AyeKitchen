import SwiftUI
import UIKit

/// Colores categóricos de las gráficas (validados para daltonismo). Se asignan por entidad, nunca por posición en pantalla.
/// Solo para marcas, líneas y columnas: el texto usa siempre los colores de texto del diseño.
enum ChartPalette {
    /// Azul, naranja, aqua, amarillo y magenta, en este orden fijo.
    static let categorical: [Color] = [
        dynamic(light: 0x257de0, dark: 0x338ced),
        dynamic(light: 0xf47230, dark: 0xe76624),
        dynamic(light: 0x00b894, dark: 0x00a888),
        dynamic(light: 0xf2a600, dark: 0xd28e05),
        dynamic(light: 0xee7fac, dark: 0xe24d8b)
    ]

    static var slotCount: Int { categorical.count }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: 1
        )
    }
}
