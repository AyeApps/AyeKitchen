import Foundation

/// El único lugar que decide en qué idioma se muestran los textos y con qué formato regional.
/// El idioma no cambia la moneda ni nada de lo que se guarda.
public enum KitchenLocale {
    /// "en" o "es", según la traducción que el sistema elija del catálogo del módulo. Cualquier otro
    /// valor (incluida la llave sin traducir, como en `swift test`) es español.
    public static var language: String {
        String(localized: "kitchen.language", bundle: .module) == "en" ? "en" : "es"
    }

    /// Formato de fechas, horas y números que acompaña a `language`.
    public static var locale: Locale {
        Locale(identifier: language == "en" ? "en_US" : "es_MX")
    }
}
