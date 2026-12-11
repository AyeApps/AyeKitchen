import Foundation
import KitchenDomain
import Observation
import os

/// El dinero viaja en centavos enteros (`*_cents`) y solo se convierte a texto para mostrarlo.
nonisolated enum Money {
    private static let currencyState = CurrencyState()

    /// Moneda del negocio abierto. La actualiza `LocalStore`. Es observable: una vista que formatea
    /// dinero se vuelve a dibujar cuando cambia.
    static var currentCurrency: String {
        get { currencyState.code }
        set { currencyState.code = newValue }
    }

    /// Símbolo corto de la moneda del negocio, para ponerlo junto a un campo de precio.
    static var currentSymbol: String {
        KitchenCurrency.symbol(for: currentCurrency, locale: KitchenLocale.locale)
    }

    static func format(cents: Int, currency: String = Money.currentCurrency) -> String {
        KitchenCurrency.format(cents: cents, code: currency, locale: KitchenLocale.locale)
    }

    /// Lo que escribió la persona sin el símbolo de su moneda ni el signo de pesos.
    static func removingSymbol(from text: String) -> String {
        KitchenCurrency.removingSymbol(from: text, code: currentCurrency, locale: KitchenLocale.locale)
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

/// Con candado porque `Money` se usa fuera del hilo principal. Solo avisa cuando la moneda cambia.
private nonisolated final class CurrencyState: Observable, Sendable {
    private let registrar = ObservationRegistrar()
    private let value = OSAllocatedUnfairLock(initialState: "MXN")

    var code: String {
        get {
            registrar.access(self, keyPath: \.code)
            return value.withLock { $0 }
        }
        set {
            guard value.withLock({ $0 }) != newValue else { return }
            registrar.withMutation(of: self, keyPath: \.code) {
                value.withLock { $0 = newValue }
            }
        }
    }
}
