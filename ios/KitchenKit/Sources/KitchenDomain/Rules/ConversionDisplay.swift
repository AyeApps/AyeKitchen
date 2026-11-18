import Foundation

// MARK: - Cómo se muestran y capturan las equivalencias (K8)
//
// Lo guardado no cambia: `IngredientConversion.quantityInBase` sigue siendo cuántas unidades base
// (g, ml o pz) son 1 de la otra unidad. Lo que cambia es cómo se le pregunta a la usuaria:
// - Ingrediente que se pesa o es líquido (base g o ml): "1 taza = [125] g" (lo de siempre).
// - Ingrediente que se cuenta (base pz): "1 pieza = [50] gramos". Se guarda el inverso (1/50 = 0.02 pz por gramo).
//
// Las cantidades entran y salen como texto decimal del dominio (`Qty.text`), no como lo escribe la usuaria:
// la app convierte con `Quantity.parse` / `Quantity.format`.

public enum ConversionDisplay {
    /// Verdadero si la equivalencia se muestra "1 pieza = X <unidad>" (ingrediente que se cuenta).
    public static func isPerPiece(_ baseUnit: BaseUnit) -> Bool {
        baseUnit == .pz
    }

    /// Cantidad que ve la usuaria en el campo a partir de lo guardado. Base g o ml: el mismo valor.
    /// Base pz: 1 / `quantityInBase`, redondeado a 6 decimales sin ceros sobrantes. Nulo si no es un número > 0.
    public static func shownAmount(quantityInBase: String, baseUnit: BaseUnit) -> String? {
        guard let value = Qty.decimal(quantityInBase), value > 0 else { return nil }
        guard isPerPiece(baseUnit) else { return quantityInBase }
        var quotient = Decimal(1) / value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &quotient, 6, .plain)
        guard rounded > 0 else { return nil }
        return Qty.text(rounded)
    }

    /// Lo que se guarda a partir de lo que escribió la usuaria (ya en texto decimal). Base g o ml: el mismo valor.
    /// Base pz: 1 / `shown`, redondeado a 10 decimales sin ceros sobrantes. Nulo si no es un número > 0
    /// o si el redondeo da cero.
    public static func quantityInBase(fromShown shown: String, baseUnit: BaseUnit) -> String? {
        guard let value = Qty.decimal(shown), value > 0 else { return nil }
        guard isPerPiece(baseUnit) else { return shown }
        var quotient = Decimal(1) / value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &quotient, 10, .plain)
        guard rounded > 0 else { return nil }
        return Qty.text(rounded)
    }
}
