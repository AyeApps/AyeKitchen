import Foundation
import KitchenDomain

/// El dinero viaja en centavos enteros (`*_cents`) y solo se convierte a texto para mostrarlo.
nonisolated enum Money {
    static func format(cents: Int, currency: String = "MXN") -> String {
        let amount = Decimal(cents) / 100
        return amount.formatted(.currency(code: currency).locale(KitchenLocale.locale))
    }

    /// Precio por unidad comparable entre marcas, desde `cost_per_base_unit` (centavos por g/ml/pz).
    /// g → "$23.50 el kg", ml → "$23.50 el litro", pz → "$3.20 la pieza" (en inglés "per kg", "per liter",
    /// "per piece"). Nulo si el texto no es un número.
    /// Igual, con la unidad de KitchenDomain (pantallas locales).
    static func formatPerUnit(costPerBaseUnit: String, baseUnit: BaseUnit) -> String? {
        guard let perBase = Decimal(string: costPerBaseUnit, locale: Locale(identifier: "en_US_POSIX")) else {
            return nil
        }
        let multiplier: Decimal = switch baseUnit {
        case .g, .ml: 1000
        case .pz: 1
        }
        var unrounded = perBase * multiplier
        var rounded = Decimal()
        NSDecimalRound(&rounded, &unrounded, 0, .plain)
        let cents = NSDecimalNumber(decimal: rounded).intValue
        let amount = format(cents: cents)
        return switch baseUnit {
        case .g: String(localized: "\(amount) el kg")
        case .ml: String(localized: "\(amount) el litro")
        case .pz: String(localized: "\(amount) la pieza")
        }
    }
}
