# Inventario, mermas y modo compras: contrato compartido (K10, I46, I47, I48)

Pedido del usuario (2026-11-27): llevar inventario de los ingredientes (cantidades, mermas, consumos de fuera), calcular lo que falta para los pedidos por adelantado, una lista de compras para ir al súper que pida los precios reales y los guarde, y sugerir dónde sale más barato según los precios registrados.

Este archivo es el **contrato**: K10 lo implementa en KitchenKit con estos nombres exactos y I46, I47 e I48 lo usan desde las pantallas. Si un bloque de pantallas necesita algo que no está aquí, se detiene y pregunta; no lo agrega a KitchenKit por su cuenta.

## Decisiones del usuario (2026-11-27)

1. **Merma de preparación** (`Ingredient.wastePercent`): porcentaje de lo que compras que se pierde al prepararlo (cáscara, hueso, lo que se queda en el molde). **Sube el costo de las recetas** que usan ese ingrediente y sube lo que hay que comprar y lo que se descuenta. Nulo = sin merma = todo como hoy.
2. **Descontar del inventario** al pasar un pedido a "en proceso", **preguntando antes**. Si el pedido se cancela o regresa a pendiente después de descontar, se pregunta si se regresan los ingredientes.
3. **Modo compras**: al palomear cada cosa se pide el precio real; al terminar se guardan los precios nuevos (historial de precios), la compra en el inventario y el **gasto en Finanzas automáticamente** (uno por tienda). Los costos de las recetas se recalculan solos porque salen del precio más reciente, y se muestra qué recetas cambiaron.
4. **La lista de compras sale solo de los pedidos** (recetas). No se agregan cosas sueltas ni se mezcla con el mínimo.
5. **Mínimo de existencias configurable** por ingrediente, con aviso en la app (no notificaciones push). Se pueden registrar **consumos de fuera** ("tomé medio kilo para otra cosa") para que cuadre el inventario.

## Modelo de datos (solo agrega; ver "Integridad de los datos" en GEMINI.md)

- `Ingredient.wastePercent: Int?`: de 1 a 90. Nulo = sin merma. (JSON `waste_percent`).
- `Ingredient.minStock: String?`: cantidad decimal en la `baseUnit` del ingrediente, mayor que cero. Nulo = sin mínimo. (JSON `min_stock`).
- `StockMovementKind`: un `struct` con `rawValue: String` (`RawRepresentable`, `Codable`, `Sendable`, `Hashable`), **no un enum**, para que una app vieja pueda leer un tipo futuro sin fallar. Constantes estáticas: `.purchase` ("purchase"), `.orderUse` ("order_use"), `.externalUse` ("external_use"), `.waste` ("waste"), `.count` ("count").
- `StockMovement` (lista nueva `KitchenData.stockMovements`, JSON `stock_movements`; si falta se lee vacía):
  - `id`, `ingredientId`, `kind: StockMovementKind`.
  - `quantity: String`: **cambio con signo** en la `baseUnit` del ingrediente. Compra positiva; uso de pedido, consumo de fuera y merma negativos; conteo = la diferencia (contado menos lo que había), puede ser cero.
  - `countedQuantity: String?`: solo en conteos, lo que se contó.
  - `presentationId: String?`: la marca comprada (solo compras, opcional).
  - `packages: Int?`: cuántos paquetes se compraron (solo compras con marca).
  - `totalCents: Int?`: lo que se pagó por esta línea (solo compras, opcional).
  - `orderId: String?`: el pedido que lo usó (solo `orderUse`).
  - `expenseId: String?`: el gasto de Finanzas que lo pagó (solo compras del modo compras).
  - `note: String?` (hasta 200 caracteres), `occurredAt: Date`, `createdAt`, `updatedAt`, `deletedAt`.
- Lo que tienes de un ingrediente = suma de `quantity` de sus movimientos activos. Nada se sobrescribe: corregir es borrar un movimiento (soft delete) o hacer un conteo.
- **Ingrediente con inventario** (`isTracked`): tiene `minStock` o al menos un movimiento activo que no sea `orderUse`. Solo a esos se les descuenta al pasar un pedido a en proceso; los demás no llevan inventario y en la lista de compras se toma lo que tienes como cero.

## Fórmulas

- **Factor de merma**: con `wastePercent` = w, factor = 100 ÷ (100 − w). Sin merma, 1.
- **Costo de una línea de receta** de ingrediente = costo de hoy × factor. Lo que se muestra como cantidad de la línea (`quantityInBase`) sigue siendo lo que pide la receta, sin merma.
- **Necesidad por pedidos**: por cada receta, las **tandas completas** de `batchNeeds(for:)` (`wholeBatches`) × lo que lleva la receta. Las subrecetas se abren de forma recursiva (hasta 10 niveles) en proporción a lo que la receta usa de su rendimiento, sin redondear tandas de subreceta. `usable` = lo que piden las recetas; `gross` = `usable` × factor de merma. Lo que se compra y lo que se descuenta es `gross`.
- **Lo que falta** = `gross` − máximo(lo que tienes, 0), si es mayor que cero. Los pedidos que ya descontaron su inventario no cuentan (su consumo ya está en lo que tienes).
- **Paquetes a comprar** de una marca = lo que falta ÷ `packageQuantity`, redondeado hacia arriba. Total = paquetes × precio más reciente.
- **Sugerencia de compra** por ingrediente: entre las marcas activas con precio, la de **menor total** para cubrir lo que falta. Si empatan, la de menor precio por unidad base. Aparte se marca cuál es la **más barata por unidad** (precio ÷ `packageQuantity`), porque puede ser otra (un paquete grande).
- Un precio es viejo con la regla que ya existe (`computePriceStaleness`, `KitchenSettings.priceStaleDays`).

## API pública de KitchenKit (la escribe K10; los bloques I la usan tal cual)

Todas son extensiones de `KitchenData` en `ios/KitchenKit/Sources/KitchenDomain/Rules/`. Las escrituras son `mutating`, reciben `ctx: MutationContext = MutationContext()`, trabajan sobre una copia y lanzan `DomainError` sin dejar nada a medias. Las cantidades que llegan de la pantalla son texto tal como se escribió, con `unitId` opcional (nulo o vacío = la `baseUnit` del ingrediente), y se convierten con `costingIndex().convertToBase`.

**Escrituras (`InventoryRules.swift`)**
- `setInventorySettings(ingredientId:wastePercent:minStock:minStockUnitId:ctx:) -> Ingredient`: `wastePercent: Int?` y `minStock: String?`. Nulo o 0 en cualquiera de los dos lo deja nulo.
- `recordPurchase(ingredientId:presentationId:packages:quantity:unitId:totalCents:occurredAt:note:ctx:) -> StockMovement`: con marca y paquetes, la cantidad es paquetes × `packageQuantity` (se ignora `quantity`); sin marca, `quantity` + `unitId`.
- `recordStockOut(ingredientId:kind:quantity:unitId:occurredAt:note:ctx:) -> StockMovement`: `kind` solo `.externalUse` o `.waste`; la cantidad llega positiva y se guarda negativa.
- `recordCount(ingredientId:counted:unitId:occurredAt:note:ctx:) -> StockMovement`.
- `deleteStockMovement(id:ctx:)`.
- `consumeOrderStock(orderId:ctx:) -> [StockMovement]`.
- `returnOrderStock(orderId:ctx:) -> Int`: cuántos movimientos regresó.

**Consultas (`InventoryQueries.swift`)**
- `stockOnHand(ingredientId:) -> Decimal`.
- `isTracked(ingredientId:) -> Bool`.
- `inventoryList(now:) -> [IngredientStock]`.
- `lowStockIngredients(now:) -> [IngredientStock]`.
- `stockHistory(ingredientId:) -> [StockMovement]`.
- `hasConsumedStock(orderId:) -> Bool`.
- `ingredientNeeds(for orders: [Order]) -> IngredientNeeds`.
- `orderStockPreview(orderId:) -> [IngredientNeed]`: lo que `consumeOrderStock` descontaría (solo ingredientes con inventario).
- `orderShortages(orderId:) -> [ShoppingItem]`: "¿Te alcanza?" para un pedido.
- `priceComparison(ingredientId:now:) -> [StorePrice]`.

**Compras (`ShoppingRules.swift`)**
- `shoppingCandidateOrders(from:to:) -> [Order]`: pedidos activos con estado pendiente o en proceso, `deliveryAt` en el rango, que **no** han descontado inventario, ordenados por `deliveryAt`.
- `shoppingList(for orders: [Order], now:) -> ShoppingList`.
- `completeShoppingTrip(purchases: [ShoppingPurchaseDraft], spentAt:ctx:) -> ShoppingTripResult`.
- `recipeCostChanges(comparedTo previous: KitchenData, now:) -> [RecipeCostChange]`.

**Tipos públicos** (todos `Sendable, Hashable`; los que tienen `id` también `Identifiable`):
- `IngredientStock`: `id` (= ingredientId), `ingredientName`, `baseUnit`, `onHand: String`, `minStock: String?`, `isBelowMin: Bool`, `isTracked: Bool`, `wastePercent: Int?`, `lastCountAt: Date?`, `lastMovementAt: Date?`.
- `IngredientNeed`: `id` (= ingredientId), `ingredientName`, `baseUnit`, `usable: String`, `gross: String`, `wastePercent: Int?`, `recipeNames: [String]` (las recetas de los pedidos que lo usan, sin repetir, en orden de aparición).
- `UnresolvedNeed`: `id` (= recipeId + ingredientId o subreceta), `recipeName`, `itemName`, `reason: String` (el `detail` del `DomainError`, por ejemplo "Define cuántos g tiene 1 taza de Harina").
- `IngredientNeeds`: `items: [IngredientNeed]` (por nombre), `unresolved: [UnresolvedNeed]`.
- `StorePrice`: `id` (= presentationId), `presentationId`, `brand`, `supplierId: String?`, `supplierName: String?`, `packageQuantity: String`, `priceCents: Int`, `pricePerBaseUnit: String` (decimal, centavos por unidad base, hasta 4 decimales), `recordedAt: Date`, `isStale: Bool`, `ageDays: Int?`.
- `PurchaseOption`: `id` (= presentationId), `price: StorePrice`, `packages: Int`, `totalCents: Int`, `coveredQuantity: String` (paquetes × `packageQuantity`), `leftover: String` (lo que sobra después de cubrir lo que falta).
- `ShoppingItem`: `id` (= ingredientId), `ingredientName`, `baseUnit`, `gross: String`, `onHand: String` (lo que se tomó en cuenta, nunca negativo), `missing: String`, `isTracked: Bool`, `wastePercent: Int?`, `recipeNames: [String]`, `options: [PurchaseOption]` (por total), `suggested: PurchaseOption?` (la primera), `cheapestPerUnitId: String?` (presentationId de la más barata por unidad base; nulo si no hay precios).
- `ShoppingStoreGroup`: `id` (= supplierId o "none" o "no-price"), `supplierId: String?`, `title: String` (nombre de la tienda, "Sin tienda" o "Sin precio registrado"), `items: [ShoppingItem]`, `estimatedTotalCents: Int` (suma de los `suggested.totalCents`).
- `ShoppingList`: `orderIds: [String]`, `groups: [ShoppingStoreGroup]` (tiendas por nombre, luego "Sin tienda", al final "Sin precio registrado"), `covered: [IngredientNeed]` (lo que ya alcanza con lo que tienes), `unresolved: [UnresolvedNeed]`, `estimatedTotalCents: Int`.
- `ShoppingPurchaseDraft` (`Codable, Sendable, Hashable`, para guardarse en el borrador del modo compras): `ingredientId`, `presentationId: String?`, `newBrand: NewBrandDraft?` (exactamente uno de los dos), `packages: Int` (≥ 1), `packagePriceCents: Int` (≥ 0, precio de un paquete).
- `NewBrandDraft` (`Codable, Sendable, Hashable`): `brand`, `supplierId: String?`, `packageQuantity: String`, `packageUnitId: String?`, `packCount: Int?`, `packItemQuantity: String?`, `packItemUnitId: String?` (los mismos que `createPresentation`).
- `ShoppingTripResult`: `movements: [StockMovement]`, `priceRecords: [PriceRecord]`, `expenses: [Expense]`, `createdPresentations: [Presentation]`.
- `RecipeCostChange`: `id` (= recipeId), `recipeName`, `oldBatchCostCents: Int`, `newBatchCostCents: Int`.
