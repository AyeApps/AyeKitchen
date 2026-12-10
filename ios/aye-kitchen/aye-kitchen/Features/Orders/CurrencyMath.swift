import Foundation
import SwiftUI
import KitchenDomain

/// Matemáticas exactas de dinero y cantidades para pedidos y pagos.
/// Regla 4 de GEMINI.md y Criterio 5: Nunca Double, solo Int en centavos y Decimal.
nonisolated enum CurrencyMath {
    static let halfUpRounding = NSDecimalNumberHandler(
        roundingMode: .plain,
        scale: 0,
        raiseOnExactness: false,
        raiseOnOverflow: false,
        raiseOnUnderflow: false,
        raiseOnDivideByZero: false
    )

    /// Convierte un monto Decimal (en pesos/moneda) a centavos enteros sin usar Double.
    static func cents(from decimal: Decimal) -> Int {
        let inCents = decimal * 100
        return NSDecimalNumber(decimal: inCents).rounding(accordingToBehavior: halfUpRounding).intValue
    }

    /// Convierte centavos enteros a Decimal (en pesos/moneda).
    static func decimal(from cents: Int) -> Decimal {
        Decimal(cents) / 100
    }

    /// Convierte centavos a texto para edición ("250" o "250.50").
    static func formatForInput(cents: Int) -> String {
        let dec = decimal(from: cents)
        let number = NSDecimalNumber(decimal: dec)
        return number.stringValue
    }

    /// Convierte texto de dinero ("$250", "250.50", "250,50") a centavos enteros con Decimal.
    /// Devuelve nil si no es un número válido mayor o igual a 0.
    static func parseCents(from text: String) -> Int? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !clean.isEmpty,
              let dec = Decimal(string: clean, locale: Locale(identifier: "en_US_POSIX")),
              dec >= 0 else {
            return nil
        }
        return cents(from: dec)
    }

    /// Subtotal de una línea de pedido: cantidad × precio unitario en centavos enteros.
    static func calculateSubtotalCents(quantity: String, unitPriceCents: Int) -> Int {
        let normalized = quantity.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let qty = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")), qty > 0 else {
            return unitPriceCents
        }
        let totalDecimal = qty * Decimal(unitPriceCents)
        return NSDecimalNumber(decimal: totalDecimal).rounding(accordingToBehavior: halfUpRounding).intValue
    }
}

/// Formateo de fechas y horas en el idioma de la app y la zona horaria del dispositivo.
nonisolated enum OrderDateFormatter {
    private static let dayHeaderFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeZone = .current
        formatter.setKitchenFormat(spanishPattern: "EEEE d 'de' MMMM", template: "EEEEMMMMd")
        return formatter
    }()

    private static let dayAbbreviationFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = KitchenLocale.locale
        formatter.timeZone = .current
        formatter.dateFormat = "EEE"
        return formatter
    }()

    private static let dayNumberFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = KitchenLocale.locale
        formatter.timeZone = .current
        formatter.dateFormat = "d"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = KitchenLocale.locale
        formatter.timeZone = .current
        formatter.dateFormat = "h:mm a"
        return formatter
    }()

    private static let fullDateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeZone = .current
        formatter.setKitchenFormat(spanishPattern: "EEEE d 'de' MMMM", template: "EEEEMMMMd")
        return formatter
    }()

    private static let paymentDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeZone = .current
        formatter.setKitchenFormat(spanishPattern: "d 'de' MMMM, h:mm a", template: "MMMMdhmma")
        return formatter
    }()

    /// Encabezado de sección: "Hoy", "Mañana" o fecha completa ("Sábado 26 de octubre").
    static func dayHeader(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return String(localized: "Hoy")
        } else if calendar.isDateInTomorrow(date) {
            return String(localized: "Mañana")
        } else {
            let str = dayHeaderFormatter.string(from: date)
            return str.prefix(1).uppercased() + str.dropFirst()
        }
    }

    /// Día abreviado en mayúsculas sin punto ("SÁB", "DOM", "LUN").
    static func dayAbbreviation(for date: Date) -> String {
        let str = dayAbbreviationFormatter.string(from: date).uppercased()
        return str.replacingOccurrences(of: ".", with: "").trimmingCharacters(in: .whitespaces)
    }

    /// Número del día ("26").
    static func dayNumber(for date: Date) -> String {
        dayNumberFormatter.string(from: date)
    }

    /// Hora en formato "4:00 pm" (en inglés "4:00 PM").
    static func timeString(for date: Date) -> String {
        let formatted = timeFormatter.string(from: date)
        // En inglés AM y PM van con mayúscula.
        let str = KitchenLocale.language == "es" ? formatted.lowercased() : formatted
        return str.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces)
    }

    /// Fecha y hora completa para encabezado de detalle ("Sábado 26 de octubre, 4:00 pm").
    static func fullDateTime(for date: Date) -> String {
        let dateStr = fullDateTimeFormatter.string(from: date)
        let capitalizedDate = dateStr.prefix(1).uppercased() + dateStr.dropFirst()

        let timeStr = timeString(for: date)
        return "\(capitalizedDate), \(timeStr)"
    }

    /// Fecha de pago ("25 de octubre, 3:30 pm").
    static func paymentDate(for date: Date) -> String {
        let formatted = paymentDateFormatter.string(from: date)
        // En inglés los meses van con mayúscula.
        let str = KitchenLocale.language == "es" ? formatted.lowercased() : formatted
        return str.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces)
    }
}

