import Foundation

/// Modificaciones y validaciones para los ajustes del negocio (bloque K3).
///
/// Reglas:
/// - `name`: recortado, de 1 a 80 caracteres.
/// - `defaultMarginPercent`: de 0 a 1000 %.
/// - `priceStaleDays`: de 1 a 3650 días.
/// - `ownerName`: opcional; recortado, vacío lo borra, máximo 40 caracteres.
/// - `currency`: 3 letras mayúsculas (ej. "MXN").
/// - Si un valor está fuera de rango o vacío, lanza `DomainError.invalidValue`.
/// - Si lanza, `KitchenData` queda intacto (operación atómica).

public struct SettingsUpdateDraft: Sendable {
    public var name: String?
    public var currency: String?
    public var defaultMarginPercent: Int?
    public var priceStaleDays: Int?
    public var timezone: String?
    public var ownerName: String?

    public init(
        name: String? = nil,
        currency: String? = nil,
        defaultMarginPercent: Int? = nil,
        priceStaleDays: Int? = nil,
        timezone: String? = nil,
        ownerName: String? = nil
    ) {
        self.name = name
        self.currency = currency
        self.defaultMarginPercent = defaultMarginPercent
        self.priceStaleDays = priceStaleDays
        self.timezone = timezone
        self.ownerName = ownerName
    }
}

extension KitchenData {
    /// Actualiza los ajustes del negocio con cambios parciales.
    ///
    /// Valida cada campo modificado y lanza `DomainError.invalidValue` con una explicación
    /// en palabras de la cocina si algún dato está fuera de rango o vacío.
    /// Si ocurre un error, los datos no se modifican.
    @discardableResult
    public mutating func updateSettings(
        draft: SettingsUpdateDraft,
        ctx: MutationContext = MutationContext()
    ) throws -> KitchenSettings {
        var clone = self
        var newSettings = clone.settings

        if let name = draft.name {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                throw DomainError.invalidValue(detail: String(localized: "El nombre del negocio no puede estar vacío", bundle: .module))
            }
            guard trimmed.count <= 80 else {
                throw DomainError.invalidValue(detail: String(localized: "El nombre del negocio no puede tener más de 80 caracteres", bundle: .module))
            }
            newSettings.name = trimmed
        }

        if let margin = draft.defaultMarginPercent {
            guard (0...1000).contains(margin) else {
                throw DomainError.invalidValue(detail: String(localized: "El margen va de 0 % a 1000 %", bundle: .module))
            }
            newSettings.defaultMarginPercent = margin
        }

        if let staleDays = draft.priceStaleDays {
            guard (1...3650).contains(staleDays) else {
                throw DomainError.invalidValue(detail: String(localized: "Los días para considerar un precio viejo van de 1 a 3650", bundle: .module))
            }
            newSettings.priceStaleDays = staleDays
        }

        if let currency = draft.currency {
            let trimmed = currency.trimmingCharacters(in: .whitespacesAndNewlines)
            let isThreeUppercase = trimmed.count == 3 && trimmed.allSatisfy { $0 >= "A" && $0 <= "Z" }
            guard isThreeUppercase else {
                throw DomainError.invalidValue(detail: String(localized: "La moneda debe tener 3 letras mayúsculas", bundle: .module))
            }
            newSettings.currency = trimmed
        }

        if let tz = draft.timezone {
            let trimmed = tz.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                throw DomainError.invalidValue(detail: String(localized: "La zona horaria no puede estar vacía", bundle: .module))
            }
            newSettings.timezone = trimmed
        }

        if let owner = draft.ownerName {
            let trimmed = owner.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                newSettings.ownerName = nil
            } else {
                guard trimmed.count <= 40 else {
                    throw DomainError.invalidValue(detail: String(localized: "Tu nombre no puede tener más de 40 caracteres", bundle: .module))
                }
                newSettings.ownerName = trimmed
            }
        }

        clone.settings = newSettings
        self = clone
        return newSettings
    }

    /// Sobrecarga conveniente con parámetros nombrados.
    @discardableResult
    public mutating func updateSettings(
        name: String? = nil,
        currency: String? = nil,
        defaultMarginPercent: Int? = nil,
        priceStaleDays: Int? = nil,
        timezone: String? = nil,
        ownerName: String? = nil,
        ctx: MutationContext = MutationContext()
    ) throws -> KitchenSettings {
        try updateSettings(
            draft: SettingsUpdateDraft(
                name: name,
                currency: currency,
                defaultMarginPercent: defaultMarginPercent,
                priceStaleDays: priceStaleDays,
                timezone: timezone,
                ownerName: ownerName
            ),
            ctx: ctx
        )
    }
}
