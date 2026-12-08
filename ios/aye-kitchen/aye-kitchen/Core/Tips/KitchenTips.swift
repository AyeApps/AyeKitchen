import SwiftUI
import TipKit

/// Consejos en contexto (TipKit). Los textos los aprobó el usuario (2026-11-06); no los cambies
/// sin preguntar. Cada pantalla coloca SU consejo con `TipView(...)` (en línea, dentro de una
/// lista) o `.popoverTip(...)` (sobre un botón), según diga el bloque I25.
///
/// Reglas: algunos consejos solo salen cuando tiene sentido. La pantalla prende su parámetro
/// (`IngredientCurrentBrandTip.ingredientHasBrands = true`) cuando se cumple la condición.
/// Una vez que la persona cierra un consejo, no vuelve a salir.
enum KitchenTips {
    private static let resetKey = "KitchenTips.resetOnNextLaunch"

    /// Llamar una sola vez al arrancar la app (`AyeKitchenApp`).
    static func configure() {
        if UserDefaults.standard.bool(forKey: resetKey) {
            try? Tips.resetDatastore()
            UserDefaults.standard.set(false, forKey: resetKey)
        }
        try? Tips.configure([
            .displayFrequency(.immediate),
            .datastoreLocation(.applicationDefault),
        ])
    }

    /// "Volver a ver los consejos" (Ajustes). TipKit solo se puede reiniciar antes de configurarse,
    /// así que se aplica la próxima vez que se abre la app.
    static func requestResetOnNextLaunch() {
        UserDefaults.standard.set(true, forKey: resetKey)
    }
}

// MARK: - Catálogo

/// Lista del Catálogo.
struct CatalogBrandsTip: Tip {
    var title: Text { Text("Un ingrediente, varias marcas") }
    var message: Text? {
        Text("Registra Harina de trigo una vez y agrégale Selecta, Tres Estrellas o las marcas que compres.")
    }
    var image: Image? { Image(systemName: "square.stack.3d.up") }
}

/// Sección de marcas de un ingrediente, cuando ya tiene al menos una marca.
struct IngredientCurrentBrandTip: Tip {
    @Parameter static var ingredientHasBrands: Bool = false

    var title: Text { Text("La que usamos") }
    var message: Text? {
        Text("Es la marca con el precio más reciente. Tus recetas la usan si no eliges otra.")
    }
    var image: Image? { Image(systemName: "checkmark.seal") }
    var rules: [Rule] {
        #Rule(Self.$ingredientHasBrands) { $0 == true }
    }
}

/// Sección "Equivalencias" del formulario de ingrediente (I30).
struct IngredientConversionsTip: Tip {
    var title: Text { Text("¿Cuánto pesa una taza?") }
    var message: Text? {
        Text("Si tus recetas dicen tazas o cucharadas, dinos cuánto pesa una de este ingrediente. Ejemplo: 1 taza de harina = 125 g; si lo cuentas por pieza, 1 huevo = 50 g.")
    }
    var image: Image? { Image(systemName: "scalemass") }
}

/// Tamaño del paquete al agregar una marca (I30).
struct BrandPackageSizeTip: Tip {
    var title: Text { Text("Lo que trae el paquete") }
    var message: Text? {
        Text("Pon lo que dice la etiqueta: 1 kg, 900 ml o 12 piezas. Con el precio sabemos cuánto te cuesta cada gramo.")
    }
    var image: Image? { Image(systemName: "shippingbox") }
}

/// Botón de Tiendas en el Catálogo (I30).
struct CatalogStoresTip: Tip {
    var title: Text { Text("Tus tiendas") }
    var message: Text? { Text("Aquí agregas, cambias de nombre o borras las tiendas donde compras.") }
    var image: Image? { Image(systemName: "storefront") }
}

// MARK: - Recetas

/// "¿Cuánto rinde?" en el editor de recetas (I30).
struct RecipeYieldTip: Tip {
    var title: Text { Text("Cuánto sale") }
    var message: Text? {
        Text("Primero cuánto te sale: piezas, o el peso o volumen total. Si después la partes, como un pastel en rebanadas, agrega las porciones.")
    }
    var image: Image? { Image(systemName: "square.grid.2x2") }
}

/// "Costos fijos" en el editor de recetas (I30).
struct RecipeFixedCostsTip: Tip {
    var title: Text { Text("Lo que no es ingrediente") }
    var message: Text? {
        Text("Agrega la caja, el gas o la luz que gasta esta receta. Se suman a lo que te cuesta.")
    }
    var image: Image? { Image(systemName: "flame") }
}

/// Selector de ingredientes de una receta, donde también salen otras recetas (I30).
struct RecipeSubrecipeTip: Tip {
    var title: Text { Text("Una receta dentro de otra") }
    var message: Text? {
        Text("El betún o el relleno pueden ser recetas propias. Agrégalas a tu pastel como si fueran un ingrediente.")
    }
    var image: Image? { Image(systemName: "square.on.square") }
}

/// Desglose de costo en el detalle de una receta.
struct RecipeChangeBrandTip: Tip {
    var title: Text { Text("Costea con otra marca") }
    var message: Text? { Text("Toca un ingrediente para costear con otra marca.") }
    var image: Image? { Image(systemName: "hand.tap") }
}

/// Selector de versiones del detalle de una receta, cuando algún ingrediente de la receta tiene
/// dos o más marcas.
struct RecipeVersionsTip: Tip {
    @Parameter static var recipeHasIngredientWithSeveralBrands: Bool = false

    var title: Text { Text("Compara marcas") }
    var message: Text? { Text("Crea versiones para comparar cuánto te sale con distintas marcas.") }
    var image: Image? { Image(systemName: "square.split.2x1") }
    var rules: [Rule] {
        #Rule(Self.$recipeHasIngredientWithSeveralBrands) { $0 == true }
    }
}

// MARK: - Pedidos

/// Formulario de pedido, cuando una línea es de una receta que rinde más de 1.
struct OrderSoldByTip: Tip {
    @Parameter static var hasRecipeYieldingSeveral: Bool = false

    var title: Text { Text("Por pieza o por tanda") }
    var message: Text? { Text("Vende por pieza o por tanda completa.") }
    var image: Image? { Image(systemName: "square.grid.3x3") }
    var rules: [Rule] {
        #Rule(Self.$hasRecipeYieldingSeveral) { $0 == true }
    }
}

// MARK: - Finanzas y Ajustes

/// Pestaña Finanzas, sección del mes.
struct FinanceExpensesTip: Tip {
    var title: Text { Text("Registra tus gastos") }
    var message: Text? { Text("Registra tus gastos para saber cuánto te queda de verdad.") }
    var image: Image? { Image(systemName: "cart") }
}

/// Fila de Respaldo en Ajustes.
struct BackupTip: Tip {
    var title: Text { Text("Tus datos están a salvo") }
    var message: Text? { Text("Tus datos viven en tu teléfono y se respaldan solos.") }
    var image: Image? { Image(systemName: "icloud.and.arrow.up") }
}

// MARK: - Inventario

/// Pantalla Inventario (lista), la primera vez.
struct InventoryIntroTip: Tip {
    var title: Text { Text("Lo que tienes, al día") }
    var message: Text? {
        Text("Tu inventario se actualiza con tus compras, tus pedidos y tus conteos. Cuenta de vez en cuando para cuadrarlo.")
    }
    var image: Image? { Image(systemName: "shippingbox") }
}

/// Detalle de un ingrediente sin inventario, sobre "Contar lo que tengo".
struct InventoryStartTip: Tip {
    var title: Text { Text("Empieza a llevar inventario") }
    var message: Text? {
        Text("Cuenta lo que tienes hoy. Desde ahí sumamos tus compras y restamos tus pedidos.")
    }
    var image: Image? { Image(systemName: "checklist") }
}

/// Detalle de un ingrediente con inventario, sobre la fila de botones, la primera vez.
struct InventoryActionsTip: Tip {
    var title: Text { Text("Compré, Contar y Ajustes") }
    var message: Text? {
        Text("Compré suma lo que surtes. Contar cuadra con lo que hay de verdad. Ajustes corrige una merma o lo que usaste fuera de la app.")
    }
    var image: Image? { Image(systemName: "arrow.left.arrow.right") }
}

/// Bloque "Por fuente" del detalle de un ingrediente, la primera vez que aparece.
struct InventorySourcesTip: Tip {
    var title: Text { Text("Por marca y a granel") }
    var message: Text? {
        Text("Aquí ves cuánto hay de cada marca y de lo que compras a granel. Si dice aprox., cuenta ese ingrediente para dejarlo exacto.")
    }
    var image: Image? { Image(systemName: "square.stack.3d.up") }
}

/// Sobre "Ajustar mínimo y merma", la primera vez.
struct InventoryMinimumTip: Tip {
    var title: Text { Text("Tu mínimo") }
    var message: Text? {
        Text("Pon cuánto no quieres que baje y te avisamos en Inicio. La merma es lo que se pierde al preparar.")
    }
    var image: Image? { Image(systemName: "bell") }
}

// MARK: - Compra

/// Hoja Compré, la primera vez.
struct PurchaseModeTip: Tip {
    var title: Text { Text("Por paquetes o a granel") }
    var message: Text? {
        Text("Por paquetes: eliges la marca y cuántos compraste. A granel: escribes la cantidad; la marca es opcional.")
    }
    var image: Image? { Image(systemName: "cart") }
    var rules: [Rule] {
        #Rule(KitchenTips.purchaseSaved) { $0.donations.count == 0 }
    }
}

/// Hoja Compré, junto al selector de tienda, solo si hay tiendas guardadas.
struct PurchaseStoreTip: Tip {
    @Parameter static var purchaseHasStores: Bool = false

    var title: Text { Text("¿Dónde compraste?") }
    var message: Text? {
        Text("Elige la tienda o el puesto. Si no está, créalo ahí mismo; luego le puedes guardar la zona y el mapa.")
    }
    var image: Image? { Image(systemName: "storefront") }
    var rules: [Rule] {
        #Rule(Self.$purchaseHasStores) { $0 == true }
        #Rule(KitchenTips.purchaseSaved) { $0.donations.count == 0 }
    }
}

// MARK: - Conteo y ajustes

/// Hoja Contar, la primera vez.
struct CountGuidedTip: Tip {
    var title: Text { Text("Cuenta cada uno") }
    var message: Text? {
        Text("Escribe lo que hay de cada marca y de lo que tienes a granel. Lo que dejes vacío se queda como estaba. Con Igual copias lo que la app espera.")
    }
    var image: Image? { Image(systemName: "list.bullet.clipboard") }
    var rules: [Rule] {
        #Rule(KitchenTips.countSaved) { $0.donations.count == 0 }
    }
}

/// Hoja Contar, sobre la primera fila de marca, la primera vez.
struct CountPackagesTip: Tip {
    var title: Text { Text("Paquetes más suelto") }
    var message: Text? {
        Text("Si tienes 2 paquetes y 200 g sueltos, escribe 2 en Paquetes y 200 en Más suelto. Nosotros sumamos.")
    }
    var image: Image? { Image(systemName: "plus.forwardslash.minus") }
    var rules: [Rule] {
        #Rule(KitchenTips.countSaved) { $0.donations.count == 0 }
    }
}

/// Sección de diferencia en Contar, la primera vez que aparece.
struct CountDifferenceTip: Tip {
    var title: Text { Text("¿De dónde sale la diferencia?") }
    var message: Text? {
        Text("Si contaste de más o de menos, cuéntanos por qué: te dieron de más, sobró, merma… Es opcional.")
    }
    var image: Image? { Image(systemName: "questionmark.circle") }
    var rules: [Rule] {
        #Rule(KitchenTips.countSaved) { $0.donations.count == 0 }
    }
}

/// Hoja Ajustes, la primera vez.
struct AdjustTip: Tip {
    var title: Text { Text("Ajustes sin contar") }
    var message: Text? {
        Text("Úsalos para corregir algo puntual: una merma, algo que sobró o faltó. Elige de qué marca sale.")
    }
    var image: Image? { Image(systemName: "slider.horizontal.3") }
    var rules: [Rule] {
        #Rule(KitchenTips.adjustSaved) { $0.donations.count == 0 }
    }
}

/// Pantalla "Uso y niveles", la primera vez.
struct UsageChartTip: Tip {
    var title: Text { Text("Cómo leer la gráfica") }
    var message: Text? {
        Text("Arriba, cuánto hay de cada marca. Abajo, cuánto se usó en pedidos. Toca un día, semana o mes para ver los números.")
    }
    var image: Image? { Image(systemName: "chart.bar.xaxis") }
}

// MARK: - Pedidos

/// Detalle del pedido, sobre la tarjeta de estado, la primera vez.
struct OrderStatusTip: Tip {
    var title: Text { Text("El estado de tu pedido") }
    var message: Text? {
        Text("Pendiente, En proceso y Entregado. Al pasar a En proceso puedes descontar los ingredientes de tu inventario.")
    }
    var image: Image? { Image(systemName: "flame") }
}

/// Hoja "Descontar del inventario", la primera vez.
struct StockDeductionTip: Tip {
    var title: Text { Text("¿De qué marca sale?") }
    var message: Text? {
        Text("Cada receta usa la marca que le fijaste. Cámbiala si ese día usaste otra, y el inventario baja de la correcta.")
    }
    var image: Image? { Image(systemName: "arrow.triangle.branch") }
    var rules: [Rule] {
        #Rule(KitchenTips.deductionConfirmed) { $0.donations.count == 0 }
    }
}

/// Hoja de pagos del pedido, la primera vez.
struct PaymentsTip: Tip {
    var title: Text { Text("Abonos") }
    var message: Text? {
        Text("Registra cada abono y te mostramos cuánto falta por cobrar.")
    }
    var image: Image? { Image(systemName: "banknote") }
    var rules: [Rule] {
        #Rule(KitchenTips.paymentSaved) { $0.donations.count == 0 }
    }
}

// MARK: - Tiendas

/// Formulario de tienda o puesto, la primera vez.
struct SupplierLocationTip: Tip {
    var title: Text { Text("Tiendas y puestos") }
    var message: Text? {
        Text("Guarda la zona (Mercado de la Cruz) y una nota para reconocerlo. Con Usar mi ubicación guardas el punto en el mapa; solo se usa en ese momento.")
    }
    var image: Image? { Image(systemName: "mappin.and.ellipse") }
    var rules: [Rule] {
        #Rule(KitchenTips.supplierSaved) { $0.donations.count == 0 }
    }
}

// MARK: - Compras

/// Lista de compras, la primera vez.
struct ShoppingListTip: Tip {
    var title: Text { Text("Tu lista de compras") }
    var message: Text? {
        Text("Armamos lo que te falta con lo que piden tus pedidos menos lo que ya tienes.")
    }
    var image: Image? { Image(systemName: "cart.badge.plus") }
}

/// Lista de compras, al palomear el primer producto; solo si la lista tiene productos.
struct ShoppingPriceTip: Tip {
    @Parameter static var shoppingHasItems: Bool = false

    var title: Text { Text("Precio real") }
    var message: Text? {
        Text("Al palomear un producto te pedimos el precio real. Así tus costos siempre están al día.")
    }
    var image: Image? { Image(systemName: "tag") }
    var rules: [Rule] {
        #Rule(Self.$shoppingHasItems) { $0 == true }
    }
}

// MARK: - Recetas

/// Detalle de receta, sobre "Tu precio", solo mientras la receta no tiene precio de venta.
struct RecipeSalePriceTip: Tip {
    @Parameter static var recipeHasNoSalePrice: Bool = false

    var title: Text { Text("Tu precio de venta") }
    var message: Text? {
        Text("Pon cuánto cobras por tanda o por pieza y calculamos tu ganancia.")
    }
    var image: Image? { Image(systemName: "dollarsign.circle") }
    var rules: [Rule] {
        #Rule(Self.$recipeHasNoSalePrice) { $0 == true }
    }
}

// MARK: - Clientes

/// Lista de clientes vacía o la primera vez.
struct CustomersTip: Tip {
    var title: Text { Text("Tus clientes") }
    var message: Text? {
        Text("Guarda su nombre, teléfono y notas para llenar tus pedidos más rápido.")
    }
    var image: Image? { Image(systemName: "person.2") }
}

/// Panel de costos de recetas (Finanzas), la primera vez.
struct RecipeCostDashboardTip: Tip {
    var title: Text { Text("Qué receta te deja más") }
    var message: Text? {
        Text("Aquí comparas el costo de tus recetas con tu precio de venta.")
    }
    var image: Image? { Image(systemName: "chart.line.uptrend.xyaxis") }
}

// MARK: - Eventos de los consejos nuevos

/// Cada evento se registra cuando la persona completa la acción; después el consejo deja de salir.
extension KitchenTips {
    nonisolated static let purchaseSaved = Tips.Event(id: "purchaseSaved")
    nonisolated static let countSaved = Tips.Event(id: "countSaved")
    nonisolated static let adjustSaved = Tips.Event(id: "adjustSaved")
    nonisolated static let deductionConfirmed = Tips.Event(id: "deductionConfirmed")
    nonisolated static let paymentSaved = Tips.Event(id: "paymentSaved")
    nonisolated static let supplierSaved = Tips.Event(id: "supplierSaved")

    /// Registra que la acción terminó bien (purchaseSaved).
    static func markPurchaseSaved() {
        Task { await purchaseSaved.donate() }
    }

    /// Registra que la acción terminó bien (countSaved).
    static func markCountSaved() {
        Task { await countSaved.donate() }
    }

    /// Registra que la acción terminó bien (adjustSaved).
    static func markAdjustSaved() {
        Task { await adjustSaved.donate() }
    }

    /// Registra que la acción terminó bien (deductionConfirmed).
    static func markDeductionConfirmed() {
        Task { await deductionConfirmed.donate() }
    }

    /// Registra que la acción terminó bien (paymentSaved).
    static func markPaymentSaved() {
        Task { await paymentSaved.donate() }
    }

    /// Registra que la acción terminó bien (supplierSaved).
    static func markSupplierSaved() {
        Task { await supplierSaved.donate() }
    }
}
