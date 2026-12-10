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
            return ("0 \(baseUnit.symbol)", true)
        }
        return ("\(Quantity.format(quantity)) \(baseUnit.symbol)", false)
    }

    /// Cambio con signo: "+2,000 g", "−250 g", "0 g".
    static func signedChange(_ quantity: String, baseUnit: BaseUnit) -> String {
        let dec = Qty.decimal(quantity) ?? 0
        if dec > 0 {
            return "+\(Quantity.format(quantity)) \(baseUnit.symbol)"
        } else if dec < 0 {
            return "−\(Quantity.format(Qty.text(-dec))) \(baseUnit.symbol)"
        } else {
            return "0 \(baseUnit.symbol)"
        }
    }

    /// Texto relativo en el idioma actual para la fecha del último conteo.
    static func relativeDateText(from date: Date, relativeTo now: Date = Date()) -> String {
        let elapsed = now.timeIntervalSince(date)
        if elapsed < 60 && elapsed >= -10 {
            return String(localized: "hace un momento")
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = KitchenLocale.locale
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

// MARK: - Fila de conteo guiado (una por fuente)

struct CountRow: Identifiable, Equatable, Sendable {
    let id = UUID()
    /// Nulo = a granel o sin marca.
    var presentationId: String?
    /// Lo que la app cree que hay en esta fuente (unidad base).
    var expected: Decimal
    var isApproximate: Bool
    /// Vacío = sin contar: se queda igual.
    var quantityText: String = ""
    var unitId: String = ""
    /// Solo filas de marca: paquetes completos; se suman a la cantidad suelta.
    var packagesText: String = ""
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
    /// Nombre para mostrar; un motivo desconocido se muestra como "Otro".
    var displayName: String {
        switch self {
        case .givenExtra: String(localized: "Me dieron de más")
        case .leftover: String(localized: "Me sobró")
        case .waste: String(localized: "Merma")
        case .used: String(localized: "Lo usé")
        default: String(localized: "Otro")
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
            case .purchase: String(localized: "Registrar compra")
            case .count: String(localized: "Contar lo que tienes")
            case .adjust: String(localized: "inventory.adjustments", defaultValue: "Ajustes")
            }
        }

        /// Línea de ayuda bajo el título de la hoja.
        var helpText: String {
            switch self {
            case .purchase: String(localized: "Registra lo que surtiste: por paquetes de una marca guardada, o a granel por cantidad.")
            case .count: String(localized: "Escribe lo que hay de cada uno. Lo que no escribas se queda como estaba. La app guarda la diferencia.")
            case .adjust: String(localized: "Corrige lo que tienes sin contar: merma, algo que sobró o faltó, o lo que usaste fuera de la app.")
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
    /// Filas del conteo guiado (solo modo conteo): una por fuente.
    var countRows: [CountRow] = []
    /// Ajustes: fuente del ajuste (nulo = a granel o sin marca).
    var adjustPresentationId: String? = nil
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
            self.countRows = buildCountRows()
        }

        if mode == .adjust {
            self.adjustPresentationId = defaultAdjustSource()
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

    // MARK: Conteo guiado por fuente

    private func buildCountRows() -> [CountRow] {
        let activeIds = Set(presentations.map(\.id))
        let defaultUnit = unitOptions.defaultUnitId
        var rows: [CountRow] = []
        var seen: Set<String> = []
        func key(_ id: String?) -> String { id ?? "\u{0}bulk" }

        for entry in store.data.stockBySource(ingredientId: ingredientId) {
            if let id = entry.presentationId, !activeIds.contains(id) { continue }
            guard seen.insert(key(entry.presentationId)).inserted else { continue }
            rows.append(CountRow(
                presentationId: entry.presentationId,
                expected: entry.expected,
                isApproximate: entry.isApproximate,
                unitId: defaultUnit
            ))
        }
        if !seen.contains(key(nil)) {
            rows.insert(CountRow(presentationId: nil, expected: 0, isApproximate: false, unitId: defaultUnit), at: 0)
            seen.insert(key(nil))
        }
        for pres in presentations where !seen.contains(key(pres.id)) {
            rows.append(CountRow(presentationId: pres.id, expected: 0, isApproximate: false, unitId: defaultUnit))
        }
        return rows
    }

    func presentation(withId id: String) -> CatalogPresentation? {
        presentations.first(where: { $0.id == id })
    }

    /// Texto de paquetes normalizado (coma o punto) como decimal; nulo si no es número.
    static func packagesValue(_ text: String) -> Decimal? {
        let normalized = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        return Qty.decimal(normalized)
    }

    /// Suma o resta medio paquete en una fila; nunca baja de 0 ni sube de 10,000.
    /// Con el campo vacío parte de lo esperado (al medio paquete más cercano), no de cero.
    func stepPackages(rowId: UUID, by delta: Decimal) {
        guard let idx = countRows.firstIndex(where: { $0.id == rowId }) else { return }
        let row = countRows[idx]
        let current: Decimal
        if row.packagesText.trimmingCharacters(in: .whitespaces).isEmpty {
            current = rowExpectedPackages(row).map { Self.rounded($0 * 2, scale: 0) / 2 } ?? 0
        } else {
            current = Self.packagesValue(row.packagesText) ?? 0
        }
        let next = min(max(current + delta, 0), 10_000)
        countRows[idx].packagesText = Qty.text(next)
    }

    private static func rounded(_ value: Decimal, scale: Int) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, scale, .plain)
        return output
    }

    /// Lo esperado de una fila de marca expresado en paquetes; nulo si no hay tamaño válido o lo esperado no es mayor que cero.
    func rowExpectedPackages(_ row: CountRow) -> Decimal? {
        guard row.presentationId != nil, let size = packageSize(row), size > 0, row.expected > 0 else { return nil }
        return row.expected / size
    }

    /// Sugerencia del campo Paquetes cuando está vacío ("1", "0.5").
    func packagesPlaceholder(_ row: CountRow) -> String {
        guard let packs = rowExpectedPackages(row) else { return "0" }
        return Qty.text(Self.rounded(packs, scale: 2))
    }

    /// Sugerencia de los campos "Más suelto" y "Hay": lo esperado en unidad base.
    func loosePlaceholder(_ row: CountRow) -> String {
        Quantity.format(Qty.text(max(row.expected, 0)))
    }

    /// Hay algo escrito en la fila (aunque sea inválido).
    func rowHasInput(_ row: CountRow) -> Bool {
        !row.packagesText.trimmingCharacters(in: .whitespaces).isEmpty
            || !row.quantityText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Vacía la fila (vuelve a "sin contar").
    func clearRow(rowId: UUID) {
        guard let idx = countRows.firstIndex(where: { $0.id == rowId }) else { return }
        countRows[idx].packagesText = ""
        countRows[idx].quantityText = ""
    }

    /// Escribe en la fila exactamente lo esperado: en paquetes (enteros o medios) si es una marca con tamaño y se puede expresar así; si no, suelto en unidad base.
    func setRowEqualToExpected(rowId: UUID) {
        guard let idx = countRows.firstIndex(where: { $0.id == rowId }) else { return }
        let row = countRows[idx]
        let expected = max(row.expected, 0)
        if row.presentationId != nil, let size = packageSize(row), size > 0 {
            let packs = expected / size
            let halves = packs * 2
            if halves == Self.rounded(halves, scale: 0), packs <= 10_000 {
                countRows[idx].packagesText = Qty.text(packs)
                countRows[idx].quantityText = ""
                return
            }
        }
        countRows[idx].packagesText = ""
        countRows[idx].quantityText = Qty.text(expected)
        countRows[idx].unitId = unitOptions.defaultUnitId
    }

    /// La fila tiene algo escrito que suma cero mientras lo esperado es mayor que cero.
    func rowWroteZero(_ row: CountRow) -> Bool {
        guard row.expected > 0, case .value(let v) = countValue(row) else { return false }
        return v == 0
    }

    /// Alguna fila declara que lo esperado es aproximado.
    var countHasApproximateRow: Bool {
        countRows.contains { $0.isApproximate }
    }

    /// Lo escrito en una fila, en unidad base.
    enum CountValue {
        case empty
        case invalid
        case value(Decimal)
    }

    /// Partes de una fila: paquetes y suelto en unidad base. `nil` en una parte = vacía; nulo en el resultado = inválida.
    private func countParts(_ row: CountRow) -> (packs: Decimal?, loose: Decimal?)? {
        var packs: Decimal?
        if let id = row.presentationId {
            let trimmed = row.packagesText.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty {
                guard let n = Self.packagesValue(trimmed), n >= 0, n <= 10_000,
                      presentation(withId: id).flatMap({ Qty.decimal($0.packageQuantity) }) != nil else { return nil }
                packs = n
            }
        }
        var loose: Decimal?
        let trimmed = row.quantityText.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            guard let ingredient,
                  let parsed = InventoryFormat.parseAllowingZero(trimmed).flatMap({ Qty.decimal($0) }),
                  let inBase = try? store.data.costingIndex().convertToBase(
                    quantity: parsed,
                    unitId: row.unitId.isEmpty ? nil : row.unitId,
                    ingredient: ingredient
                  ), inBase >= 0 else { return nil }
            loose = inBase
        }
        return (packs, loose)
    }

    private func packageSize(_ row: CountRow) -> Decimal? {
        row.presentationId.flatMap { presentation(withId: $0) }.flatMap { Qty.decimal($0.packageQuantity) }
    }

    func countValue(_ row: CountRow) -> CountValue {
        guard let parts = countParts(row) else { return .invalid }
        if parts.packs == nil && parts.loose == nil { return .empty }
        let packsBase = (parts.packs ?? 0) * (packageSize(row) ?? 0)
        return .value(packsBase + (parts.loose ?? 0))
    }

    /// Lo que cuenta la fila para el total: lo escrito, o lo esperado si no se escribió.
    private func countedBase(_ row: CountRow) -> Decimal? {
        switch countValue(row) {
        case .empty: return max(row.expected, 0)
        case .invalid: return nil
        case .value(let v): return v
        }
    }

    var countHasWrittenRow: Bool {
        countRows.contains { if case .value = countValue($0) { return true } else { return false } }
    }

    var countHasInvalidRow: Bool {
        countRows.contains { if case .invalid = countValue($0) { return true } else { return false } }
    }

    /// Entradas por fuente para las reglas y su total; nulo si no hay nada escrito o algo es inválido.
    private func countBySourceInputs() -> (total: Decimal, inputs: [CountBySourceInput])? {
        guard mode == .count, countHasWrittenRow, !countHasInvalidRow else { return nil }
        var total: Decimal = 0
        var inputs: [CountBySourceInput] = []
        for row in countRows {
            guard let value = countedBase(row) else { return nil }
            total += value
            inputs.append(CountBySourceInput(presentationId: row.presentationId, quantity: Qty.text(value), unitId: nil))
        }
        return (total, inputs)
    }

    /// Total del conteo en unidad base (lo no escrito cuenta como lo esperado), o nulo si no hay nada válido.
    var countTotalInBase: Decimal? {
        countBySourceInputs()?.total
    }

    /// "Total: 2,500 g", o "Total: —" si todavía no hay nada válido.
    var countTotalText: String {
        guard let ingredient, let total = countTotalInBase else { return String(localized: "Total: —") }
        return String(localized: "Total: \(Quantity.format(Qty.text(total))) \(ingredient.baseUnit.symbol)")
    }

    func rowName(_ row: CountRow) -> String {
        guard let id = row.presentationId, let pres = presentation(withId: id) else { return String(localized: "A granel o sin marca") }
        return "\(pres.brand) · \(packageText(for: pres))"
    }

    func rowBrandName(_ row: CountRow) -> String {
        brandName(forId: row.presentationId) ?? String(localized: "A granel o sin marca")
    }

    func rowExpectedText(_ row: CountRow) -> String {
        guard let ingredient else { return "" }
        let amount = "\(Quantity.format(Qty.text(max(row.expected, 0)))) \(ingredient.baseUnit.symbol)"
        var text = String(localized: "Deberías tener \(amount)")
        if let packs = rowExpectedPackages(row), let size = packageSize(row) {
            let packsText = Quantity.format(Qty.text(Self.rounded(packs, scale: 2)))
            let sizeText = "\(Quantity.format(Qty.text(size))) \(ingredient.baseUnit.symbol)"
            text = packs == 1
                ? String(localized: "Deberías tener \(amount) (\(packsText) paquete de \(sizeText))")
                : String(localized: "Deberías tener \(amount) (\(packsText) paquetes de \(sizeText))")
        }
        return row.isApproximate ? String(localized: "\(text) (aprox.)") : text
    }

    /// Diferencia de una fila escrita (escrito menos esperado); nulo si no está escrita.
    func rowDifference(_ row: CountRow) -> Decimal? {
        guard case .value(let v) = countValue(row) else { return nil }
        return v - max(row.expected, 0)
    }

    func rowDifferenceText(_ row: CountRow) -> String? {
        guard let ingredient, let diff = rowDifference(row) else { return nil }
        if diff == 0 { return String(localized: "Igual") }
        return InventoryFormat.signedChange(Qty.text(diff), baseUnit: ingredient.baseUnit)
    }

    /// "2 paquetes de 1,000 g + 200 g = 2,200 g" cuando hay algo escrito y válido en una fila de marca; solo suelto, "200 g".
    func rowSummaryText(_ row: CountRow) -> String? {
        guard let ingredient, let parts = countParts(row),
              parts.packs != nil || parts.loose != nil,
              case .value(let total) = countValue(row) else { return nil }
        let unit = ingredient.baseUnit.symbol
        func fmt(_ d: Decimal) -> String { "\(Quantity.format(Qty.text(d))) \(unit)" }
        var pieces: [String] = []
        if let packs = parts.packs, let size = packageSize(row) {
            let packsText = Quantity.format(Qty.text(packs))
            pieces.append(packs == 1
                ? String(localized: "\(packsText) paquete de \(fmt(size))")
                : String(localized: "\(packsText) paquetes de \(fmt(size))"))
        }
        if let loose = parts.loose { pieces.append(fmt(loose)) }
        if parts.packs == nil { return pieces.first }
        return "\(pieces.joined(separator: " + ")) = \(fmt(total))"
    }

    private func spokenUnit(_ unit: BaseUnit) -> String {
        switch unit {
        case .g: String(localized: "gramos")
        case .ml: String(localized: "mililitros")
        case .pz: String(localized: "piezas")
        }
    }

    func rowAccessibilityLabel(_ row: CountRow) -> String {
        guard let ingredient else { return "" }
        let unit = spokenUnit(ingredient.baseUnit)
        var parts = [rowBrandName(row)]
        parts.append(String(localized: "deberías tener \(Quantity.format(Qty.text(max(row.expected, 0)))) \(unit)"))
        if case .value(let v) = countValue(row), let diff = rowDifference(row) {
            if let cp = countParts(row), let packs = cp.packs {
                let packsText = Quantity.format(Qty.text(packs))
                if let loose = cp.loose {
                    let looseText = Quantity.format(Qty.text(loose))
                    parts.append(packs == 1
                        ? String(localized: "hay \(packsText) paquete más \(looseText) \(unit)")
                        : String(localized: "hay \(packsText) paquetes más \(looseText) \(unit)"))
                } else {
                    parts.append(packs == 1
                        ? String(localized: "hay \(packsText) paquete")
                        : String(localized: "hay \(packsText) paquetes"))
                }
                parts.append(String(localized: "\(Quantity.format(Qty.text(v))) \(unit) en total"))
            } else {
                parts.append(String(localized: "hay \(Quantity.format(Qty.text(v))) \(unit)"))
            }
            if diff == 0 {
                parts.append(String(localized: "sin diferencia"))
            } else {
                let mag = Quantity.format(Qty.text(diff < 0 ? -diff : diff))
                parts.append(diff > 0
                    ? String(localized: "diferencia más \(mag)")
                    : String(localized: "diferencia menos \(mag)"))
            }
        } else {
            parts.append(String(localized: "sin contar"))
        }
        return parts.joined(separator: ", ")
    }

    // MARK: Fuente del ajuste

    /// Fuente con mayor saldo entre las activas; si no hay saldo, a granel o sin marca.
    private func defaultAdjustSource() -> String? {
        let activeIds = Set(presentations.map(\.id))
        let best = store.data.stockBySource(ingredientId: ingredientId)
            .filter { $0.presentationId == nil || activeIds.contains($0.presentationId!) }
            .filter { $0.expected > 0 }
            .max { $0.expected < $1.expected }
        return best?.presentationId
    }

    /// Etiqueta del menú de fuente: "Hershey's · 500 g" (con el esperado si se conoce).
    func adjustSourceLabel(_ id: String?) -> String {
        let name = brandName(forId: id) ?? String(localized: "A granel o sin marca")
        guard let ingredient,
              let entry = store.data.stockBySource(ingredientId: ingredientId).first(where: { $0.presentationId == id }) else {
            return name
        }
        return "\(name) · \(Quantity.format(Qty.text(max(entry.expected, 0)))) \(ingredient.baseUnit.symbol)"
    }

    // MARK: Pedidos en proceso (I65)

    /// Un pedido en proceso que usa este ingrediente (solo informativo al contar).
    struct InProcessOrderNotice: Identifiable {
        let id: String
        let customerName: String
        let deliveryAt: Date
        /// Cantidad en la unidad base del ingrediente.
        let quantity: Decimal
        let isConsumed: Bool
        /// Nombres de marca; nulo equivale a "A granel o sin marca".
        let brandNames: [String]
    }

    /// Pedidos en proceso que usan este ingrediente, el más próximo primero. Vacío fuera del modo conteo.
    var inProcessOrderNotices: [InProcessOrderNotice] {
        guard mode == .count else { return [] }
        let data = store.data
        var result: [InProcessOrderNotice] = []
        for order in data.orders where order.isActive && order.status == .enProceso {
            let consumed = data.hasConsumedStock(orderId: order.id)
            var total = Decimal(0)
            var presentationIds: [String?] = []
            if consumed {
                let moves = data.stockMovements.filter {
                    $0.isActive && $0.kind == .orderUse && $0.orderId == order.id && $0.ingredientId == ingredientId
                }
                for move in moves {
                    let qty = Qty.decimal(move.quantity) ?? 0
                    total += qty < 0 ? -qty : qty
                    presentationIds.append(move.presentationId)
                }
            } else {
                for line in data.orderStockPlan(orderId: order.id) where line.ingredientId == ingredientId {
                    total += Qty.decimal(line.quantity) ?? 0
                    presentationIds.append(line.presentationId)
                }
            }
            guard !presentationIds.isEmpty, total > 0 else { continue }
            var names: [String] = []
            for pid in presentationIds {
                let name = brandName(forId: pid) ?? (pid == nil ? String(localized: "A granel o sin marca") : String(localized: "Marca borrada"))
                if !names.contains(name) { names.append(name) }
            }
            result.append(InProcessOrderNotice(
                id: order.id,
                customerName: order.customerName,
                deliveryAt: order.deliveryAt,
                quantity: total,
                isConsumed: consumed,
                brandNames: names
            ))
        }
        return result.sorted { $0.deliveryAt < $1.deliveryAt }
    }

    /// Ya descontado del inventario para pedidos en proceso, en unidad base.
    var inProcessConsumedTotal: Decimal {
        inProcessOrderNotices.filter(\.isConsumed).reduce(Decimal(0)) { $0 + $1.quantity }
    }

    /// Destinado a pedidos en proceso que todavía no se descuentan, en unidad base.
    var inProcessPendingTotal: Decimal {
        inProcessOrderNotices.filter { !$0.isConsumed }.reduce(Decimal(0)) { $0 + $1.quantity }
    }

    private var baseUnitLabel: String {
        ingredient?.baseUnit.symbol ?? ""
    }

    func inProcessQuantityText(_ quantity: Decimal) -> String {
        "\(Quantity.format(Qty.text(quantity))) \(baseUnitLabel)"
    }

    /// "Pedido de Ana · entrega 12 dic · 250 g · ya descontado".
    func inProcessLineText(_ notice: InProcessOrderNotice) -> String {
        let date = notice.deliveryAt.formatted(.dateTime.day().month(.abbreviated).locale(KitchenLocale.locale))
        let quantity = inProcessQuantityText(notice.quantity)
        var text = notice.isConsumed
            ? String(localized: "Pedido de \(notice.customerName) · entrega \(date) · \(quantity) · ya descontado")
            : String(localized: "Pedido de \(notice.customerName) · entrega \(date) · \(quantity) · aún no descontado")
        if notice.brandNames.count == 1, notice.brandNames[0] != String(localized: "A granel o sin marca") {
            text += " · \(notice.brandNames[0])"
        }
        return text
    }

    var inProcessConsumedSentence: String? {
        let total = inProcessConsumedTotal
        guard total > 0 else { return nil }
        return String(localized: "Ya descontamos \(inProcessQuantityText(total)) de tu inventario para esos pedidos. Si siguen separados en tu cocina, no los cuentes: se verían como extra.")
    }

    var inProcessPendingSentence: String? {
        let total = inProcessPendingTotal
        guard total > 0 else { return nil }
        return String(localized: "\(inProcessQuantityText(total)) son para pedidos que todavía no descuentas. Cuéntalos normal; se descuentan cuando descuentes el pedido.")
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
        let amount = "\(Quantity.format(Qty.text(differenceMagnitude))) \(ingredient.baseUnit.symbol)"
        return differenceSign > 0 ? String(localized: "Te sobran \(amount)") : String(localized: "Te faltan \(amount)")
    }

    /// "Sin explicar: 5 g" o "Todo explicado".
    var unexplainedText: String {
        guard let ingredient else { return "" }
        if unexplainedMagnitude == 0 { return String(localized: "Todo explicado") }
        return String(localized: "Sin explicar: \(Quantity.format(Qty.text(unexplainedMagnitude))) \(ingredient.baseUnit.symbol)")
    }

    var sourcesWarningText: String? {
        if sourcesExceedDifference {
            return String(localized: "Lo que explicas pasa de la diferencia. Baja alguna cantidad.")
        }
        if sourcesHaveInvalid {
            return String(localized: "Revisa las cantidades de los orígenes: deben ser mayores que cero.")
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
        return "= \(Quantity.format(Qty.text(total))) \(ingredient.baseUnit.symbol)"
    }

    var expectedOnHandText: String {
        guard let ingredient else { return "0" }
        let current = store.data.stockOnHand(ingredientId: ingredientId)
        let shown = max(current, 0)
        return "\(Quantity.format(Qty.text(shown))) \(ingredient.baseUnit.symbol)"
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
            unitId: selectedUnitId.isEmpty ? nil : selectedUnitId,
            presentationId: adjustPresentationId
        )) != nil else { return nil }
        let after = max(copy.stockOnHand(ingredientId: ingredientId), 0)
        return "\(Quantity.format(Qty.text(after))) \(ingredient.baseUnit.symbol)"
    }

    /// Merma y uso fuera de la app siempre restan; solo el ajuste elige dirección.
    var effectiveDirection: KitchenData.AdjustmentDirection {
        adjustKind == .adjustment ? adjustDirection : .subtract
    }

    var commentPlaceholder: String {
        if adjustKind == .waste { return String(localized: "¿Qué pasó? Ej. se cayó, se humedeció") }
        if adjustKind == .externalUse { return String(localized: "¿Para qué lo usaste?") }
        return String(localized: "¿Por qué ajustas? Ej. conteo general, error al registrar")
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
                            presentationId: adjustPresentationId,
                            ctx: ctx
                        )
                    }
                case .count:
                    if let guided = countBySourceInputs() {
                        // El total ya está en unidad base: sin unidad, recordCount lo toma como base.
                        try data.recordCount(
                            ingredientId: ingredientId,
                            counted: Qty.text(guided.total),
                            unitId: nil,
                            occurredAt: occurredAt,
                            note: note,
                            sources: sourceInputs(),
                            countedBySource: guided.inputs,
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
