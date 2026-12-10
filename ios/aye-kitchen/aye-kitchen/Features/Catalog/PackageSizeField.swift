import SwiftUI
import KitchenDomain

// MARK: - Estado compartido del tamaño del paquete

@Observable
final class PackageSizeInput {
    let store: LocalStore
    var quantityText: String
    var selectedUnit: KitchenUnit?
    var packItemQuantityText: String
    var selectedPackItemUnit: KitchenUnit?
    var baseUnit: BaseUnit
    var conversions: [IngredientConversion]

    private var isBulkUpdatingSilently: Bool = false

    /// Modo de compra por mayoreo (caja o reja con varias piezas iguales).
    var isBulk: Bool = false {
        didSet {
            guard isBulk != oldValue else { return }
            guard !isBulkUpdatingSilently else { return }
            if isBulk {
                // Al encender: si la unidad elegida no es de base pieza, elige pz
                if selectedUnit?.baseUnit != .pz {
                    let all = store.data.availableKitchenUnits()
                    selectedUnit = all.first(where: { $0.id == "sys.pz" }) ?? all.first(where: { $0.baseUnit == .pz })
                }
                // Si el campo de cantidad tenía algo que no es un entero de piezas, déjalo vacío
                if !isQuantityIntegerOfPieces {
                    quantityText = ""
                }
                // Rellena "Cada una trae" como hoy lo hace onEnterPiecesMode (si hay equivalencia de pz y la base no es pz)
                onEnterPiecesMode()
            } else {
                // Al apagar: vuelve a la unidad por defecto del paquete simple y deja vacío packItemQuantityText; no inventes una cantidad.
                selectDefaultUnit()
                packItemQuantityText = ""
            }
        }
    }

    /// Alias observable para compatibilidad con el resto de la app.
    /// Significa exactamente `isBulk` para los tres tipos (g, ml y pz).
    var isPiecesMode: Bool {
        get { isBulk }
        set { isBulk = newValue }
    }

    init(
        store: LocalStore = .shared,
        baseUnit: BaseUnit = .g,
        conversions: [IngredientConversion] = [],
        quantityText: String = "1",
        packItemQuantityText: String = "",
        isBulk: Bool = false
    ) {
        self.store = store
        self.baseUnit = baseUnit
        self.conversions = conversions
        self.quantityText = quantityText
        self.packItemQuantityText = packItemQuantityText
        self.isBulk = isBulk
        if isBulk {
            let all = store.data.availableKitchenUnits()
            self.selectedUnit = all.first(where: { $0.id == "sys.pz" }) ?? all.first(where: { $0.baseUnit == .pz })
            selectDefaultPackItemUnit()
        } else {
            selectDefaultUnit()
            selectDefaultPackItemUnit()
        }
    }

    // MARK: - Unidades de los menús

    /// Unidades disponibles para el selector principal según el modo:
    /// - Apagado (paquete simple): unidades de la misma base del ingrediente (primero factor "1")
    ///   y las que tienen equivalencia en el ingrediente.
    /// - Encendido (mayoreo): solo unidades de base pieza (pz primero, luego docena y las demás).
    var availableUnits: [KitchenUnit] {
        if isBulk {
            return availableBulkUnits
        } else {
            return availableSimpleUnits
        }
    }

    private var availableSimpleUnits: [KitchenUnit] {
        let all = store.data.availableKitchenUnits()
        var result: [KitchenUnit] = []
        var seenIds = Set<String>()

        func appendUnits(_ list: [KitchenUnit]) {
            for u in list {
                if !seenIds.contains(u.id) {
                    seenIds.insert(u.id)
                    result.append(u)
                }
            }
        }

        // 1. Misma base del ingrediente (primero factor "1")
        let sameBase = all.filter { $0.baseUnit == baseUnit }
        if let factorOne = sameBase.first(where: { $0.factorToBase == "1" }) {
            appendUnits([factorOne])
        }
        appendUnits(sameBase)

        // 2. Unidades con equivalencia en el ingrediente
        let convUnitIds = Set(conversions.map(\.unitId))
        let convUnits = all.filter { convUnitIds.contains($0.id) }
        appendUnits(convUnits)

        return result
    }

    private var availableBulkUnits: [KitchenUnit] {
        let all = store.data.availableKitchenUnits()
        let pzUnits = all.filter { $0.baseUnit == .pz }
        var result: [KitchenUnit] = []
        var seenIds = Set<String>()

        func appendUnits(_ list: [KitchenUnit]) {
            for u in list {
                if !seenIds.contains(u.id) {
                    seenIds.insert(u.id)
                    result.append(u)
                }
            }
        }

        // pz primero (factor "1" o id "sys.pz")
        if let pzFactorOne = pzUnits.first(where: { $0.id == "sys.pz" }) ?? pzUnits.first(where: { $0.factorToBase == "1" }) {
            appendUnits([pzFactorOne])
        }
        // luego docena
        if let doc = pzUnits.first(where: { $0.id == "sys.doc" }) ?? pzUnits.first(where: { $0.factorToBase == "12" }) {
            appendUnits([doc])
        }
        // y las demás de base pieza
        appendUnits(pzUnits)

        return result
    }

    /// Unidades para "Cada una trae": solo las de la misma base del ingrediente,
    /// por defecto la de factor "1".
    var availablePackItemUnits: [KitchenUnit] {
        let all = store.data.availableKitchenUnits()
        let sameBase = all.filter { $0.baseUnit == baseUnit }
        var result: [KitchenUnit] = []
        if let factorOne = sameBase.first(where: { $0.factorToBase == "1" }) {
            result.append(factorOne)
        }
        for u in sameBase where u.id != result.first?.id {
            result.append(u)
        }
        return result
    }

    // MARK: - Modo mayoreo / piezas

    private var isQuantityIntegerOfPieces: Bool {
        guard let parsed = Quantity.parse(quantityText),
              let dec = Decimal(string: parsed) else {
            return false
        }
        var rounded = Decimal()
        var copy = dec
        NSDecimalRound(&rounded, &copy, 0, .plain)
        guard rounded == dec else { return false }
        let count = (dec as NSDecimalNumber).intValue
        return count >= 1 && count <= 10_000
    }

    /// Número de piezas en modo mayoreo: cantidad × factorToBase de la unidad (ej. 2 docenas = 24).
    var piecesDecimal: Decimal? {
        guard isPiecesMode,
              let parsed = Quantity.parse(quantityText),
              let qtyDec = Decimal(string: parsed),
              let unit = selectedUnit,
              let factor = Decimal(string: unit.factorToBase),
              factor > 0 else {
            return nil
        }
        return qtyDec * factor
    }

    /// Comprueba si el número de piezas calculado es un entero.
    var isPiecesInteger: Bool {
        guard let pieces = piecesDecimal else { return false }
        var rounded = Decimal()
        var copy = pieces
        NSDecimalRound(&rounded, &copy, 0, .plain)
        return rounded == pieces
    }

    /// Número entero de piezas entre 1 y 10,000 en modo mayoreo; nulo si no es válido.
    var packCount: Int? {
        guard isPiecesMode,
              let pieces = piecesDecimal,
              isPiecesInteger else {
            return nil
        }
        let count = (pieces as NSDecimalNumber).intValue
        guard count >= 1 && count <= 10_000 else {
            return nil
        }
        return count
    }

    /// Mensaje de aviso cuando las piezas son inválidas en modo mayoreo.
    var piecesWarningText: String? {
        guard isPiecesMode else { return nil }
        let trimmed = quantityText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        guard let pieces = piecesDecimal else { return nil }
        if !isPiecesInteger {
            return String(localized: "Las piezas tienen que ser un número entero.")
        }
        let count = (pieces as NSDecimalNumber).intValue
        if count < 1 || count > 10_000 {
            return String(localized: "Las piezas del paquete deben ser entre 1 y 10,000.")
        }
        return nil
    }

    // MARK: - Validez y Total

    var isValid: Bool {
        if isPiecesMode {
            guard packCount != nil else { return false }
            guard Quantity.parse(packItemQuantityText) != nil else { return false }
            guard selectedPackItemUnit != nil else { return false }
            return true
        } else {
            guard Quantity.parse(quantityText) != nil else { return false }
            guard selectedUnit != nil else { return false }
            return true
        }
    }

    /// Total en la unidad base cuando se puede calcular.
    var totalInBase: Decimal? {
        guard isValid else { return nil }
        if isPiecesMode {
            guard let count = packCount,
                  let itemQtyStr = Quantity.parse(packItemQuantityText),
                  let itemQtyDec = Decimal(string: itemQtyStr),
                  let packItemUnit = selectedPackItemUnit,
                  let factor = Decimal(string: packItemUnit.factorToBase),
                  factor > 0 else {
                return nil
            }
            let itemInBase = itemQtyDec * factor
            return Decimal(count) * itemInBase
        } else {
            guard let qtyStr = Quantity.parse(quantityText),
                  let qtyDec = Decimal(string: qtyStr),
                  let unit = selectedUnit else {
                return nil
            }
            if unit.baseUnit == baseUnit {
                let factor = Decimal(string: unit.factorToBase) ?? 1
                return qtyDec * factor
            } else if let conv = conversions.first(where: { $0.unitId == unit.id }),
                      let convDec = Decimal(string: conv.quantityInBase) {
                return qtyDec * convDec
            }
            return nil
        }
    }

    var totalInBaseText: String? {
        guard let total = totalInBase else { return nil }
        return "\(Quantity.format(Qty.text(total))) \(baseUnit.symbol)"
    }

    // MARK: - Métodos de cambio y carga

    func selectUnit(_ unit: KitchenUnit) {
        selectedUnit = unit
    }

    private func onEnterPiecesMode() {
        selectDefaultPackItemUnit()
        if baseUnit != .pz, let conv = conversions.first(where: { $0.unitId == "sys.pz" }) {
            packItemQuantityText = Quantity.format(conv.quantityInBase).replacingOccurrences(of: ",", with: "")
        }
    }

    func selectDefaultUnit() {
        let units = availableUnits
        if isBulk {
            if let pzUnit = units.first(where: { $0.id == "sys.pz" }) ?? units.first(where: { $0.baseUnit == .pz }) {
                selectedUnit = pzUnit
                return
            }
        }
        if let matchOne = units.first(where: { $0.baseUnit == baseUnit && $0.factorToBase == "1" }) {
            selectedUnit = matchOne
        } else {
            selectedUnit = units.first
        }
    }

    func selectDefaultPackItemUnit() {
        let units = availablePackItemUnits
        if let matchOne = units.first(where: { $0.factorToBase == "1" }) {
            selectedPackItemUnit = matchOne
        } else {
            selectedPackItemUnit = units.first
        }
    }

    /// Carga los valores de una marca existente.
    func load(presentation: Presentation) {
        if let count = presentation.packCount, let itemQty = presentation.packItemQuantity {
            isBulkUpdatingSilently = true
            isBulk = true
            isBulkUpdatingSilently = false
            quantityText = "\(count)"
            let all = store.data.availableKitchenUnits()
            selectedUnit = all.first(where: { $0.id == "sys.pz" }) ?? all.first(where: { $0.baseUnit == .pz })
            packItemQuantityText = Quantity.format(itemQty).replacingOccurrences(of: ",", with: "")
            selectDefaultPackItemUnit()
        } else {
            isBulkUpdatingSilently = true
            isBulk = false
            isBulkUpdatingSilently = false
            quantityText = Quantity.format(presentation.packageQuantity).replacingOccurrences(of: ",", with: "")
            selectDefaultUnit()
            packItemQuantityText = ""
            selectDefaultPackItemUnit()
        }
    }

    func updateBaseUnit(_ newBaseUnit: BaseUnit, conversions newConversions: [IngredientConversion]) {
        self.baseUnit = newBaseUnit
        self.conversions = newConversions
        validateOrResetUnits()
    }

    func updateConversions(_ newConversions: [IngredientConversion]) {
        self.conversions = newConversions
        validateOrResetUnits()
    }

    private func validateOrResetUnits() {
        let available = availableUnits
        if let current = selectedUnit {
            if !available.contains(where: { $0.id == current.id }) {
                selectDefaultUnit()
            }
        } else {
            selectDefaultUnit()
        }

        let packUnits = availablePackItemUnits
        if let currentPack = selectedPackItemUnit {
            if !packUnits.contains(where: { $0.id == currentPack.id }) {
                selectDefaultPackItemUnit()
            }
        } else {
            selectDefaultPackItemUnit()
        }

        if isPiecesMode && packItemQuantityText.isEmpty {
            onEnterPiecesMode()
        }
    }
}

// MARK: - Vista compartida de tamaño del paquete

struct PackageSizeField: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Bindable var input: PackageSizeInput
    var isInvalid: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Tamaño del paquete")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            Toggle(isOn: $input.isBulk) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Compra por mayoreo")
                        .font(.body)
                        .foregroundStyle(.inkPrimary)
                    Text("Una caja o reja con varias piezas iguales.")
                        .font(.footnote)
                        .foregroundStyle(.inkMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .tint(Color.accentColor)

            if input.isBulk {
                bulkInputs
            } else {
                simpleInputs
            }
        }
    }

    private var simpleInputs: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: Spacing.sm) {
                    quantityInput
                    unitMenu
                }
            } else {
                HStack(spacing: Spacing.sm) {
                    quantityInput
                    unitMenu
                        .frame(minWidth: 100)
                }
            }
        }
        .padding(.top, Spacing.xs)
    }

    private var bulkInputs: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("¿Cuántas trae?")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: Spacing.sm) {
                    quantityInput
                    unitMenu
                }
            } else {
                HStack(spacing: Spacing.sm) {
                    quantityInput
                    unitMenu
                        .frame(minWidth: 100)
                }
            }

            if let warning = input.piecesWarningText {
                Text(warning)
                    .font(.footnote)
                    .foregroundStyle(.warningText)
                    .padding(.horizontal, Spacing.xs)
            }

            Text("Cada una trae")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)
                .padding(.top, Spacing.xs)

            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: Spacing.sm) {
                    packItemQuantityInput
                    packItemUnitMenu
                }
            } else {
                HStack(spacing: Spacing.sm) {
                    packItemQuantityInput
                    packItemUnitMenu
                        .frame(minWidth: 100)
                }
            }

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(bulkExampleText)
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)

                if input.isValid, let totalText = input.totalInBaseText {
                    Text("En total: \(totalText)")
                        .font(.footnote)
                        .foregroundStyle(.inkMuted)
                }
            }
            .padding(.horizontal, Spacing.xs)
        }
        .padding(.top, Spacing.xs)
    }

    private var bulkExampleText: String {
        switch input.baseUnit {
        case .g:
            String(localized: "Por ejemplo, una caja de 10 bolsas de 1 kg.")
        case .ml:
            String(localized: "Por ejemplo, una reja de 24 botes de 900 ml.")
        case .pz:
            String(localized: "Por ejemplo, una caja de 12 paquetes de 30 piezas.")
        }
    }

    private var isQuantityInvalidBorder: Bool {
        if isInvalid && Quantity.parse(input.quantityText) == nil {
            return true
        }
        if input.isPiecesMode {
            if isInvalid && input.packCount == nil {
                return true
            }
            if !input.quantityText.isEmpty && !input.isPiecesInteger && Quantity.parse(input.quantityText) != nil {
                return true
            }
        }
        return false
    }

    private var isPackItemQuantityInvalidBorder: Bool {
        if isInvalid && Quantity.parse(input.packItemQuantityText) == nil {
            return true
        }
        return false
    }

    private var quantityInput: some View {
        TextField("1", text: $input.quantityText)
            .keyboardType(.decimalPad)
            .font(.body)
            .foregroundStyle(.inkPrimary)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(
                        isQuantityInvalidBorder ? Color.warningText : Color.borderInput,
                        lineWidth: isQuantityInvalidBorder ? 2 : 1.5
                    )
            }
            .accessibilityLabel(input.isBulk ? String(localized: "¿Cuántas trae?") : String(localized: "Cantidad del paquete"))
    }

    private var unitMenu: some View {
        Menu {
            ForEach(input.availableUnits) { unit in
                Button("\(unit.displayName) (\(unit.displayAbbreviation))") {
                    input.selectUnit(unit)
                }
            }
        } label: {
            HStack(spacing: Spacing.xs) {
                Text(input.selectedUnit?.displayAbbreviation ?? String(localized: "Unidad"))
                    .font(.body.weight(.bold))
                    .foregroundStyle(.inkPrimary)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.inkMuted)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(Color.borderInput, lineWidth: 1.5)
            }
        }
        .accessibilityLabel(input.isBulk ? String(localized: "Unidad de empaque: \(input.selectedUnit?.displayAbbreviation ?? "")") : String(localized: "Unidad: \(input.selectedUnit?.displayAbbreviation ?? "")"))
    }

    private var packItemQuantityInput: some View {
        TextField("1", text: $input.packItemQuantityText)
            .keyboardType(.decimalPad)
            .font(.body)
            .foregroundStyle(.inkPrimary)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(
                        isPackItemQuantityInvalidBorder ? Color.warningText : Color.borderInput,
                        lineWidth: isPackItemQuantityInvalidBorder ? 2 : 1.5
                    )
            }
            .accessibilityLabel("Cantidad de cada pieza")
    }

    private var packItemUnitMenu: some View {
        Menu {
            ForEach(input.availablePackItemUnits) { unit in
                Button("\(unit.displayName) (\(unit.displayAbbreviation))") {
                    input.selectedPackItemUnit = unit
                }
            }
        } label: {
            HStack(spacing: Spacing.xs) {
                Text(input.selectedPackItemUnit?.displayAbbreviation ?? String(localized: "Unidad"))
                    .font(.body.weight(.bold))
                    .foregroundStyle(.inkPrimary)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.inkMuted)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(Color.borderInput, lineWidth: 1.5)
            }
        }
        .accessibilityLabel("Unidad de cada pieza: \(input.selectedPackItemUnit?.displayAbbreviation ?? "")")
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Harina en mayoreo (g) - Claro") {
    let store = LocalStore.preview()
    let input = PackageSizeInput(
        store: store,
        baseUnit: .g,
        conversions: [],
        quantityText: "10",
        packItemQuantityText: "1",
        isBulk: true
    )
    if let kgUnit = store.data.availableKitchenUnits().first(where: { $0.id == "sys.kg" }) {
        input.selectedPackItemUnit = kgUnit
    }
    return PackageSizeField(input: input)
        .padding()
}

#Preview("Leche en mayoreo (ml) - Claro") {
    let store = LocalStore.preview()
    let input = PackageSizeInput(
        store: store,
        baseUnit: .ml,
        conversions: [],
        quantityText: "24",
        packItemQuantityText: "900",
        isBulk: true
    )
    return PackageSizeField(input: input)
        .padding()
}

#Preview("Huevos en mayoreo (pz) - Claro") {
    let store = LocalStore.preview()
    let input = PackageSizeInput(
        store: store,
        baseUnit: .pz,
        conversions: [],
        quantityText: "12",
        packItemQuantityText: "30",
        isBulk: true
    )
    return PackageSizeField(input: input)
        .padding()
}

#Preview("Paquete simple (g) - Claro") {
    let store = LocalStore.preview()
    let input = PackageSizeInput(
        store: store,
        baseUnit: .g,
        conversions: [],
        quantityText: "1",
        isBulk: false
    )
    return PackageSizeField(input: input)
        .padding()
}

#Preview("Mayoreo en AX3 - Accesibilidad") {
    let store = LocalStore.preview()
    let input = PackageSizeInput(
        store: store,
        baseUnit: .ml,
        conversions: [],
        quantityText: "24",
        packItemQuantityText: "900",
        isBulk: true
    )
    return PackageSizeField(input: input)
        .padding()
        .dynamicTypeSize(.accessibility3)
}
#endif
