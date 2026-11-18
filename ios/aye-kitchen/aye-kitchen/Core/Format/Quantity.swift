import Foundation

/// Las cantidades viajan como string decimal ("0.5", "1000") para no perder precisión.
nonisolated enum Quantity {
    /// "1000" → "1,000"; "0.50" → "0.5". Si el texto no es un número, lo devuelve igual.
    static func format(_ value: String) -> String {
        guard let decimal = Decimal(string: value, locale: Locale(identifier: "en_US_POSIX")) else { return value }
        return decimal.formatted(.number.precision(.fractionLength(0...3)).locale(Locale(identifier: "es_MX")))
    }

    /// Lo que escribe la usuaria ("1,5" o "1.5") → string decimal para el backend; nulo si no es un número > 0.
    static func parse(_ text: String) -> String? {
        let normalized = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let decimal = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")), decimal > 0 else {
            return nil
        }
        return "\(decimal)"
    }
}

/// Cantidad con el nombre de su unidad en singular o plural ("1 taza", "25 mililitros", "0.5 tazas",
/// "2 onzas líquidas", "3 latas grandes"). Pedido del usuario (2026-11-18): "25 mililitro" debe decir "25 mililitros".
///
/// Singular solo si la cantidad es exactamente 1 (en español los decimales van en plural: "0.5 tazas").
/// Los nombres de unidad se guardan en singular (`KitchenUnit.name`): se pluraliza cada palabra hasta la
/// primera preposición ("taza de café" → "tazas de café"). Una palabra que ya termina en "s" no cambia.
nonisolated enum UnitName {
    /// "25" + "mililitro" → "25 mililitros". Sin nombre, solo la cantidad formateada.
    static func withQuantity(_ quantity: String, name: String?) -> String {
        let formatted = Quantity.format(quantity)
        guard let name = name?.trimmingCharacters(in: .whitespaces), !name.isEmpty else { return formatted }
        return "\(formatted) \(forQuantity(quantity, name: name))"
    }

    /// Solo el nombre, en singular o plural según la cantidad.
    static func forQuantity(_ quantity: String, name: String) -> String {
        let isOne = Decimal(string: quantity, locale: Locale(identifier: "en_US_POSIX")) == 1
        return isOne ? name : plural(name)
    }

    /// "mililitro" → "mililitros"; "onza líquida" → "onzas líquidas"; "taza de café" → "tazas de café";
    /// "nuez" → "nueces"; "sobre" → "sobres"; "pan" → "panes".
    static func plural(_ name: String) -> String {
        let stops: Set<String> = ["de", "del", "con", "para", "sin", "en", "a", "al", "y"]
        var reachedStop = false
        let words = name.split(separator: " ", omittingEmptySubsequences: false).map { raw -> String in
            let word = String(raw)
            if reachedStop || word.isEmpty { return word }
            if stops.contains(word.lowercased()) {
                reachedStop = true
                return word
            }
            return pluralWord(word)
        }
        return words.joined(separator: " ")
    }

    private static func pluralWord(_ word: String) -> String {
        guard let last = word.last, last.isLetter else { return word }
        let lower = last.lowercased()
        // Abreviaturas ("g", "ml", "kg", "pz", "oz", "cda"…) no se pluralizan.
        let abbreviations: Set<String> = ["oz", "cda", "cdta", "doc", "lb", "fl", "l"]
        if abbreviations.contains(word.lowercased()) || !word.lowercased().contains(where: { "aeiouáéíóú".contains($0) }) {
            return word
        }
        if lower == "s" || lower == "x" { return word }
        if "aeiouáéó".contains(lower) { return word + "s" }
        if lower == "z" { return String(word.dropLast()) + "ces" }
        if "íú".contains(lower) { return word + "es" }
        return word + "es"
    }
}
