import Foundation
import KitchenDomain
import Observation

// MARK: - Helpers compartidos de formato y unidades para inventario

nonisolated enum InventoryFormat {
    /// Acepta números >= 0 (para conteos que pueden ser 0). Acepta coma o punto.
    static func parseAllowingZero(_ text: String) -> String? {
        let normalized = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let decimal = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")), decimal >= 0 else {
            return nil
        }
        return "\(decimal)"
    }

    /// Si el inventario es negativo, se muestra "0 <unidad>" y `isNegative = true`.
    static func nonNegativeOnHand(_ quantity: String, baseUnit: BaseUnit) -> (text: String, isNegative: Bool) {
        let dec = Qty.decimal(quantity) ?? 0
        if dec < 0 {
            return ("0 \(baseUnit.rawValue)", true)
        }
        return ("\(Quantity.format(quantity)) \(baseUnit.rawValue)", false)
    }

    /// Cambio con signo: "+2,000 g", "−250 g", "0 g".
    static func signedChange(_ quantity: String, baseUnit: BaseUnit) -> String {
        let dec = Qty.decimal(quantity) ?? 0
        if dec > 0 {
            return "+\(Quantity.format(quantity)) \(baseUnit.rawValue)"
        } else if dec < 0 {
            return "−\(Quantity.format(Qty.text(-dec))) \(baseUnit.rawValue)"
        } else {
            return "0 \(baseUnit.rawValue)"
        }
    }

    /// Texto relativo en español para la fecha del último conteo.
    static func relativeDateText(from date: Date, relativeTo now: Date = Date()) -> String {
        let elapsed = now.timeIntervalSince(date)
        if elapsed < 60 && elapsed >= -10 {
            return "hace un momento"
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "es_MX")
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

struct InventoryUnitOptions: Sendable {
    let eligibleUnits: [KitchenUnit]
    let primaryUnits: [KitchenUnit]
    let moreUnits: [KitchenUnit]
    let defaultUnitId: String

    init(ingredient: Ingredient, availableUnits: [CatalogUnit]) {
        let conversionIds = Set(ingredient.conversions.map(\.unitId))
        let eligible = availableUnits
            .filter { $0.baseUnit == ingredient.baseUnit || conversionIds.contains($0.id) }
            .map(\.unit)

        let primaryAbbrs: [String] = switch ingredient.baseUnit {
        case .g: ["g", "kg", "tz", "cda", "cdta"]
        case .ml: ["ml", "l", "tz", "cda", "cdta"]
        case .pz: ["pz", "doc"]
        }

        let primary = primaryAbbrs.compactMap { abbr in
            eligible.first(where: { $0.abbreviation == abbr })
        }
        let primaryIds = Set(primary.map(\.id))
        let more = eligible.filter { !primaryIds.contains($0.id) }

        let systemBaseId = SystemUnits.id(forAbbreviation: ingredient.baseUnit.rawValue)
        let defaultId = eligible.first(where: { $0.id == systemBaseId })?.id
            ?? eligible.first(where: { $0.baseUnit == ingredient.baseUnit && $0.factorToBase == "1" })?.id
            ?? eligible.first?.id
            ?? ""

        self.eligibleUnits = eligible
        self.primaryUnits = primary
        self.moreUnits = more
        self.defaultUnitId = defaultId
    }

    func unit(for id: String) -> KitchenUnit? {
        eligibleUnits.first(where: { $0.id == id })
    }

    func isUnitInMore(_ id: String) -> Bool {
        moreUnits.contains(where: { $0.id == id })
    }
}

// MARK: - Línea de conteo (modo "Contar lo que tengo")

struct CountLine: Identifiable, Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case loose
        case packages
    }

    let id = UUID()
    var kind: Kind
    // Suelta
    var quantityText: String = ""
    var unitId: String = ""
    // Paquetes
    var presentationId: String = ""
    var packagesText: String = "1"
}

// MARK: - Origen de la diferencia de un conteo (I58)

struct SourceLine: Identifiable, Equatable, Sendable {
    let id = UUID()
    var reason: StockSourceReason
    /// Nulo = a granel o sin marca.
    var presentationId: String?
    var quantityText: String = ""
    var unitId: String = ""
}

extension StockSourceReason {
    /// Nombre en español; un motivo desconocido se muestra como "Otro".
    var displayName: String {
        switch self {
        case .givenExtra: "Me dieron de más"
        case .leftover: "Me sobró"
        case .waste: "Merma"
        case .used: "Lo usé"
        default: "Otro"
        }
    }

    /// Motivos que aplican según el signo de la diferencia (positivo = sobra).
    static func available(forPositiveDifference positive: Bool) -> [StockSourceReason] {
        positive ? [.givenExtra, .leftover, .other] : [.waste, .used, .other]
    }
}

// MARK: - Modelo de registro de movimiento de inventario

@Observable final class StockMovementModel {
    enum Mode: String, Identifiable, Sendable {
        case purchase
        case count
        case adjust

        var id: String { rawValue }

        var title: String {
            switch self {
            case .purchase: "Registrar compra"
            case .count: "Contar lo que tienes"
            case .adjust: "Ajustes"
            }
        }

        /// Línea de ayuda bajo el título de la hoja.
        var helpText: String {
            switch self {
            case .purchase: "Registra lo que surtiste: por paquetes de una marca guardada, o a granel por cantidad."
            case .count: "Cuenta lo que tienes ahora, suelto o en paquetes. La app guarda la diferencia."
            case .adjust: "Corrige lo que tienes sin contar: merma, algo que sobró o faltó, o lo que usaste fuera de la app."
            }
        }
    }

    let ingredientId: String
    let mode: Mode
    private let store: LocalStore

    // Compra
    /// Marca elegida en el modo por paquetes.
    var selectedPresentationId: String? = nil
    var packages: Int = 1
    var totalPriceText: String = ""
    /// Verdadero = compra por paquetes de una marca guardada; falso = a granel.
    var purchaseByPackages: Bool = true
    /// Marca opcional de la compra a granel.
    var bulkPresentationId: String? = nil
    /// Tienda o puesto de la compra.
    var supplier: SupplierSelection = .none
    /// Si la persona eligió la tienda a mano, ya no se preselecciona la de la marca.
    private(set) var supplierChosenByHand = false

    // Ajustes
    var adjustKind: StockMovementKind = .waste
    var adjustDirection: KitchenData.AdjustmentDirection = .subtract

    // Comunes
    var quantityText: String = ""
    var selectedUnitId: String = ""
    var noteText: String = ""
    /// Líneas del conteo (solo modo conteo): siempre hay al menos una.
    var countLines: [CountLine] = []
    /// Orígenes de la diferencia del conteo (opcionales).
    var sourceLines: [SourceLine] = []
    var occurredAt: Date = Date()
    var errorMessage: String?
    /// Verdadero en cuanto se guardó: un doble toque en "Guardar" no registra el movimiento dos veces.
    private(set) var didSave = false

    init(ingredientId: String, mode: Mode, store: LocalStore = .shared) {
        self.ingredientId = ingredientId
        self.mode = mode
        self.store = store

        if let ing = store.data.ingredients.first(where: { $0.id == ingredientId && $0.isActive }) {
            let options = InventoryUnitOptions(ingredient: ing, availableUnits: store.data.availableUnits())
            self.selectedUnitId = options.defaultUnitId
        }

        if mode == .purchase {
            self.selectedPresentationId = presentations.first?.id
            self.purchaseByPackages = !presentations.isEmpty
            applyBrandSupplier()
        }

        if mode == .count {
            self.countLines = [CountLine(kind: .loose, unitId: selectedUnitId)]
        }
    }

    // MARK: Tienda de la compra

    /// Marca activa según el modo de compra (por paquetes o a granel).
    var activePurchasePresentationId: String? {
        purchaseByPackages ? selectedPresentationId : bulkPresentationId
    }

    /// Preselecciona la tienda de la marca mientras la persona no haya elegido otra a mano.
    func applyBrandSupplier() {
        guard !supplierChosenByHand else { return }
        if let id = activePurchasePresentationId,
           let pres = presentation(withId: id),
           let sid = pres.supplierId,
           let name = store.data.suppliers.first(where: { $0.id == sid && $0.isActive })?.name {
            supplier = .existing(id: sid, name: name)
        } else {
            supplier = .none
        }
    }

    /// Deja seleccionada la marca recién creada según el modo actual de compra.
    /// Si todavía no había marca elegida para por paquetes, también la deja lista ahí.
    func selectNewBrand(id: String) {
        if purchaseByPackages {
            selectedPresentationId = id
        } else {
            bulkPresentationId = id
            if selectedPresentationId == nil {
                selectedPresentationId = id
            }
        }
        applyBrandSupplier()
    }

    /// Nombre de la marca elegida, o nulo si no hay.
    func brandName(forId id: String?) -> String? {
        guard let id else { return nil }
        return presentation(withId: id)?.brand
    }

    func chooseSupplier(_ selection: SupplierSelection) {
        supplier = selection
        supplierChosenByHand = true
    }

    // MARK: Líneas de conteo

    func addLooseLine() {
        countLines.append(CountLine(kind: .loose, unitId: unitOptions.defaultUnitId))
    }

    func addPackagesLine() {
        guard let first = presentations.first else { return }
        countLines.append(CountLine(kind: .packages, presentationId: first.id))
    }

    func removeCountLine(id: UUID) {
        guard countLines.count > 1 else { return }
        countLines.removeAll { $0.id == id }
    }

    func presentation(withId id: String) -> CatalogPresentation? {
        presentations.first(where: { $0.id == id })
    }

    /// Texto de paquetes normalizado (coma o punto) como decimal; nulo si no es número.
    static func packagesValue(_ text: String) -> Decimal? {
        let normalized = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        return Qty.decimal(normalized)
    }

    /// Suma o resta medio paquete; nunca baja de 0.5 ni sube de 10,000.
    func stepPackages(lineId: UUID, by delta: Decimal) {
        guard let idx = countLines.firstIndex(where: { $0.id == lineId }) else { return }
        let current = Self.packagesValue(countLines[idx].packagesText) ?? 0.5
        let next = min(max(current + delta, 0.5), 10_000)
        countLines[idx].packagesText = Qty.text(next)
    }

    /// Líneas sueltas con texto, listas para las reglas. Nulo si alguna con texto es inválida.
    private func countRuleLines() -> (loose: [CountLooseLine], packages: [CountPackageLine])? {
        var loose: [CountLooseLine] = []
        var packages: [CountPackageLine] = []
        for line in countLines {
            switch line.kind {
            case .loose:
                let trimmed = line.quantityText.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty { continue }
                guard let parsed = InventoryFormat.parseAllowingZero(trimmed) else { return nil }
                loose.append(CountLooseLine(quantity: parsed, unitId: line.unitId.isEmpty ? nil : line.unitId))
            case .packages:
                guard let value = Self.packagesValue(line.packagesText), value > 0, value <= 10_000,
                      !line.presentationId.isEmpty else { return nil }
                packages.append(CountPackageLine(presentationId: line.presentationId, packages: Qty.text(value)))
            }
        }
        guard !loose.isEmpty || !packages.isEmpty else { return nil }
        return (loose, packages)
    }

    /// Total del conteo en unidad base, o nulo si no hay líneas válidas.
    var countTotalInBase: Decimal? {
        guard mode == .count, let lines = countRuleLines() else { return nil }
        return try? store.data.countTotalInBase(
            ingredientId: ingredientId,
            looseLines: lines.loose,
            packageLines: lines.packages
        )
    }

    /// "Total: 2,500 g", o "Total: —" si todavía no hay nada válido.
    var countTotalText: String {
        guard let ingredient, let total = countTotalInBase else { return "Total: —" }
        return "Total: \(Quantity.format(Qty.text(total))) \(ingredient.baseUnit.rawValue)"
    }

    // MARK: Origen de la diferencia (I58)

    /// Total contado menos lo que la app cree que tienes (misma fuente que usa recordCount).
    var countDifference: Decimal? {
        guard let total = countTotalInBase else { return nil }
        return total - store.data.stockOnHand(ingredientId: ingredientId)
    }

    /// 1 si sobra, -1 si falta, 0 si no hay diferencia o no hay total válido.
    var differenceSign: Int {
        guard let diff = countDifference else { return 0 }
        return diff > 0 ? 1 : (diff < 0 ? -1 : 0)
    }

    var availableSourceReasons: [StockSourceReason] {
        StockSourceReason.available(forPositiveDifference: differenceSign >= 0)
    }

    /// Ajusta las líneas de origen cuando cambia el signo de la diferencia.
    func syncSourcesToDifference() {
        let sign = differenceSign
        if sign == 0 {
            if !sourceLines.isEmpty { sourceLines = [] }
            return
        }
        let allowed = availableSourceReasons
        for idx in sourceLines.indices where !allowed.contains(sourceLines[idx].reason) {
            sourceLines[idx].reason = .other
        }
    }

    /// Valor de una línea de origen en unidad base: nulo si está vacía, `.invalid` si no sirve.
    private enum SourceValue {
        case empty
        case invalid
        case value(Decimal)
    }

    private func sourceValue(_ line: SourceLine) -> SourceValue {
        let trimmed = line.quantityText.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return .empty }
        guard let ingredient,
              let parsed = Qty.decimal(trimmed.replacingOccurrences(of: ",", with: ".")), parsed > 0,
              let inBase = try? store.data.costingIndex().convertToBase(
                quantity: parsed,
                unitId: line.unitId.isEmpty ? nil : line.unitId,
                ingredient: ingredient
              ), inBase > 0 else { return .invalid }
        return .value(inBase)
    }

    /// Verdadero si alguna línea con texto es inválida (o su motivo no aplica al signo).
    var sourcesHaveInvalid: Bool {
        let allowed = availableSourceReasons
        return sourceLines.contains { line in
            if case .invalid = sourceValue(line) { return true }
            if case .value = sourceValue(line), !allowed.contains(line.reason) { return true }
            return false
        }
    }

    /// Suma de lo explicado en unidad base (líneas con cantidad válida).
    var explainedMagnitude: Decimal {
        sourceLines.reduce(Decimal(0)) { acc, line in
            if case .value(let v) = sourceValue(line) { return acc + v }
            return acc
        }
    }

    var differenceMagnitude: Decimal {
        guard let diff = countDifference else { return 0 }
        return diff < 0 ? -diff : diff
    }

    var unexplainedMagnitude: Decimal {
        max(differenceMagnitude - explainedMagnitude, 0)
    }

    var sourcesExceedDifference: Bool {
        explainedMagnitude > differenceMagnitude
    }

    /// "Te sobran 20 g" / "Te faltan 20 g"; nulo si no hay diferencia.
    var differenceSummaryText: String? {
        guard let ingredient, differenceSign != 0 else { return nil }
        let amount = "\(Quantity.format(Qty.text(differenceMagnitude))) \(ingredient.baseUnit.rawValue)"
        return differenceSign > 0 ? "Te sobran \(amount)" : "Te faltan \(amount)"
    }

    /// "Sin explicar: 5 g" o "Todo explicado".
    var unexplainedText: String {
        guard let ingredient else { return "" }
        if unexplainedMagnitude == 0 { return "Todo explicado" }
        return "Sin explicar: \(Quantity.format(Qty.text(unexplainedMagnitude))) \(ingredient.baseUnit.rawValue)"
    }

    var sourcesWarningText: String? {
        if sourcesExceedDifference {
            return "Lo que explicas pasa de la diferencia. Baja alguna cantidad."
        }
        if sourcesHaveInvalid {
            return "Revisa las cantidades de los orígenes: deben ser mayores que cero."
        }
        return nil
    }

    func addSourceLine() {
        let reason = availableSourceReasons[0]
        var line = SourceLine(reason: reason, unitId: unitOptions.defaultUnitId)
        let remaining = unexplainedMagnitude
        if remaining > 0, unitOptions.unit(for: line.unitId)?.factorToBase == "1" {
            line.quantityText = Qty.text(remaining)
        }
        sourceLines.append(line)
    }

    func removeSourceLine(id: UUID) {
        sourceLines.removeAll { $0.id == id }
    }

    /// Orígenes válidos para recordCount; nulo si no hay o no hay diferencia.
    private func sourceInputs() -> [CountSourceInput]? {
        guard differenceSign != 0 else { return nil }
        let inputs: [CountSourceInput] = sourceLines.compactMap { line in
            guard case .value = sourceValue(line) else { return nil }
            return CountSourceInput(
                reason: line.reason,
                presentationId: line.presentationId,
                quantity: line.quantityText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."),
                unitId: line.unitId.isEmpty ? nil : line.unitId
            )
        }
        return inputs.isEmpty ? nil : inputs
    }

    var ingredient: Ingredient? {
        store.data.ingredients.first(where: { $0.id == ingredientId && $0.isActive })
    }

    var presentations: [CatalogPresentation] {
        (try? store.data.presentations(forIngredient: ingredientId)) ?? []
    }

    var unitOptions: InventoryUnitOptions {
        guard let ingredient else {
            return InventoryUnitOptions(
                ingredient: Ingredient(
                    id: ingredientId,
                    name: "",
                    baseUnit: .g,
                    createdAt: Date(),
                    updatedAt: Date()
                ),
                availableUnits: []
            )
        }
        return InventoryUnitOptions(ingredient: ingredient, availableUnits: store.data.availableUnits())
    }

    var selectedPresentation: CatalogPresentation? {
        guard let selectedPresentationId else { return nil }
        return presentations.first(where: { $0.id == selectedPresentationId })
    }

    func presentationOptionLabel(_ presentation: CatalogPresentation) -> String {
        let pkg = packageText(for: presentation)
        if let supplier = presentation.supplierName?.trimmingCharacters(in: .whitespacesAndNewlines), !supplier.isEmpty {
            return "\(presentation.brand) · \(supplier) · \(pkg)"
        }
        return "\(presentation.brand) · \(pkg)"
    }

    var packagesEquivalentText: String? {
        guard let pres = selectedPresentation,
              let ingredient,
              let pkgQty = Qty.decimal(pres.packageQuantity) else {
            return nil
        }
        let total = Decimal(packages) * pkgQty
        return "= \(Quantity.format(Qty.text(total))) \(ingredient.baseUnit.rawValue)"
    }

    var expectedOnHandText: String {
        guard let ingredient else { return "0" }
        let current = store.data.stockOnHand(ingredientId: ingredientId)
        let shown = max(current, 0)
        return "\(Quantity.format(Qty.text(shown))) \(ingredient.baseUnit.rawValue)"
    }

    /// Cantidad del ajuste en unidad base con el signo que se guardaría, o nulo si no es válida.
    var adjustResultText: String? {
        guard mode == .adjust, let ingredient, let parsedQty = Quantity.parse(quantityText) else { return nil }
        var copy = store.data
        guard (try? copy.recordAdjustment(
            ingredientId: ingredientId,
            kind: adjustKind,
            direction: effectiveDirection,
            quantity: parsedQty,
            unitId: selectedUnitId.isEmpty ? nil : selectedUnitId
        )) != nil else { return nil }
        let after = max(copy.stockOnHand(ingredientId: ingredientId), 0)
        return "\(Quantity.format(Qty.text(after))) \(ingredient.baseUnit.rawValue)"
    }

    /// Merma y uso fuera de la app siempre restan; solo el ajuste elige dirección.
    var effectiveDirection: KitchenData.AdjustmentDirection {
        adjustKind == .adjustment ? adjustDirection : .subtract
    }

    var commentPlaceholder: String {
        if adjustKind == .waste { return "¿Qué pasó? Ej. se cayó, se humedeció" }
        if adjustKind == .externalUse { return "¿Para qué lo usaste?" }
        return "¿Por qué ajustas? Ej. conteo general, error al registrar"
    }

    private var parsedTotalCents: Int? {
        let trimmed = totalPriceText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        return RecordPriceModel.parsePriceCents(trimmed)
    }

    private var isTotalPriceValid: Bool {
        let trimmed = totalPriceText.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty || RecordPriceModel.parsePriceCents(trimmed) != nil
    }

    var canSave: Bool {
        guard !didSave, ingredient != nil else { return false }
        switch mode {
        case .purchase:
            guard isTotalPriceValid else { return false }
            if purchaseByPackages {
                return selectedPresentationId != nil && packages >= 1 && packages <= 99
            } else {
                return Quantity.parse(quantityText) != nil
            }
        case .adjust:
            return Quantity.parse(quantityText) != nil
        case .count:
            guard countTotalInBase != nil else { return false }
            return !sourcesHaveInvalid && !sourcesExceedDifference
        }
    }

    func save() -> Bool {
        guard canSave else { return false }
        errorMessage = nil

        let trimmedNote = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = trimmedNote.isEmpty ? nil : trimmedNote
        let unitId = selectedUnitId.isEmpty ? nil : selectedUnitId

        do {
            try store.mutate { data, ctx in
                switch mode {
                case .purchase:
                    if purchaseByPackages, let presId = selectedPresentationId {
                        try data.recordPurchase(
                            ingredientId: ingredientId,
                            presentationId: presId,
                            packages: packages,
                            totalCents: parsedTotalCents,
                            occurredAt: occurredAt,
                            note: note,
                            supplierId: supplier.supplierId,
                            ctx: ctx
                        )
                    } else if let parsedQty = Quantity.parse(quantityText) {
                        try data.recordPurchase(
                            ingredientId: ingredientId,
                            presentationId: bulkPresentationId,
                            quantity: parsedQty,
                            unitId: unitId,
                            totalCents: parsedTotalCents,
                            occurredAt: occurredAt,
                            note: note,
                            supplierId: supplier.supplierId,
                            ctx: ctx
                        )
                    }
                case .adjust:
                    if let parsedQty = Quantity.parse(quantityText) {
                        try data.recordAdjustment(
                            ingredientId: ingredientId,
                            kind: adjustKind,
                            direction: effectiveDirection,
                            quantity: parsedQty,
                            unitId: unitId,
                            occurredAt: occurredAt,
                            note: note,
                            ctx: ctx
                        )
                    }
                case .count:
                    if let lines = countRuleLines() {
                        let total = try data.countTotalInBase(
                            ingredientId: ingredientId,
                            looseLines: lines.loose,
                            packageLines: lines.packages
                        )
                        // El total ya está en unidad base: sin unidad, recordCount lo toma como base.
                        try data.recordCount(
                            ingredientId: ingredientId,
                            counted: Qty.text(total),
                            unitId: nil,
                            occurredAt: occurredAt,
                            note: note,
                            sources: sourceInputs(),
                            ctx: ctx
                        )
                    }
                }
            }
            didSave = true
            return true
        } catch let domainError as DomainError {
            errorMessage = domainError.detail
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
