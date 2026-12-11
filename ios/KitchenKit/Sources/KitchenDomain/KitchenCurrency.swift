import Foundation

/// Las monedas que puede elegir un negocio y cómo se muestra su dinero (bloque I78).
/// Todas tienen dos decimales porque el dinero se guarda en centavos enteros.
/// Cambiar la moneda no convierte ningún importe: solo cambia el símbolo.
public struct KitchenCurrency: Identifiable, Equatable, Sendable {
    /// Código de 3 letras, el mismo que se guarda en `KitchenSettings.currency`.
    public let code: String
    /// Símbolo corto, para ponerlo junto a un campo de precio.
    public let symbol: String

    public var id: String { code }

    /// Nombre para mostrar. Un código fuera de la lista usa el nombre del sistema, o el código.
    public var name: String {
        switch code {
        case "MXN": String(localized: "Peso mexicano", bundle: .module)
        case "USD": String(localized: "Dólar estadounidense", bundle: .module)
        case "CAD": String(localized: "Dólar canadiense", bundle: .module)
        case "EUR": String(localized: "Euro", bundle: .module)
        case "GBP": String(localized: "Libra esterlina", bundle: .module)
        case "GTQ": String(localized: "Quetzal guatemalteco", bundle: .module)
        case "PEN": String(localized: "Sol peruano", bundle: .module)
        case "DOP": String(localized: "Peso dominicano", bundle: .module)
        case "ARS": String(localized: "Peso argentino", bundle: .module)
        case "BRL": String(localized: "Real brasileño", bundle: .module)
        default: KitchenLocale.locale.localizedString(forCurrencyCode: code) ?? code
        }
    }

    public static let offered: [KitchenCurrency] = [
        KitchenCurrency(code: "MXN", symbol: "$"),
        KitchenCurrency(code: "USD", symbol: "$"),
        KitchenCurrency(code: "CAD", symbol: "$"),
        KitchenCurrency(code: "EUR", symbol: "€"),
        KitchenCurrency(code: "GBP", symbol: "£"),
        KitchenCurrency(code: "GTQ", symbol: "Q"),
        KitchenCurrency(code: "PEN", symbol: "S/"),
        KitchenCurrency(code: "DOP", symbol: "$"),
        KitchenCurrency(code: "ARS", symbol: "$"),
        KitchenCurrency(code: "BRL", symbol: "R$"),
    ]

    /// La lista para un selector. Si la moneda guardada no está en ella, va al final para no
    /// cambiarla sin querer.
    public static func options(including savedCode: String) -> [KitchenCurrency] {
        if offered.contains(where: { $0.code == savedCode }) {
            return offered
        }
        return offered + [KitchenCurrency(code: savedCode, symbol: symbol(for: savedCode, locale: KitchenLocale.locale))]
    }

    /// La moneda de la región si está en la lista; si no, pesos mexicanos.
    public static func suggestedCode(for locale: Locale) -> String {
        guard let code = locale.currency?.identifier, offered.contains(where: { $0.code == code }) else {
            return "MXN"
        }
        return code
    }

    /// Símbolo corto de cualquier código. Fuera de la lista, el que use el sistema.
    public static func symbol(for code: String, locale: Locale) -> String {
        if let currency = offered.first(where: { $0.code == code }) {
            return currency.symbol
        }
        let zero = Decimal(0)
            .formatted(.currency(code: code).presentation(.narrow).precision(.fractionLength(0)).locale(locale))
        return String(zero.filter { !$0.isNumber && !$0.isWhitespace })
    }

    /// Centavos como texto, con el símbolo corto (sin prefijo de país: "$", no "MX$").
    public static func format(cents: Int, code: String, locale: Locale) -> String {
        let text = (Decimal(cents) / 100)
            .formatted(.currency(code: code).presentation(.narrow).locale(locale))
        // El sistema no tiene símbolo corto para algunas (PEN sale como código): se usa el nuestro.
        guard let currency = offered.first(where: { $0.code == code }) else { return text }
        return text.replacingOccurrences(of: code, with: currency.symbol)
    }

    /// Quita de lo que escribió la persona el símbolo de su moneda y el signo de pesos.
    public static func removingSymbol(from text: String, code: String, locale: Locale) -> String {
        // Primero el símbolo completo: "R$" contiene "$".
        text.replacingOccurrences(of: symbol(for: code, locale: locale), with: "")
            .replacingOccurrences(of: "$", with: "")
    }
}
