Bloque K10. Rama `main`. Corre solo y primero; I46, I47 e I48 esperan a que Claude lo audite. Pedido del usuario (2026-11-27): inventario, mermas, consumos de fuera, lo que falta para los pedidos, modo compras con precios reales y sugerencia de dónde sale más barato. Claude **no** dejó esqueleto: el diseño completo y los nombres exactos están en `docs/agy/_inventario.md`, que es el contrato que las pantallas van a usar. Este bloque toca el formato de datos (solo agrega) y Claude lo revisará línea por línea.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque K10 de AyeKitchen: inventario, mermas y modo compras en KitchenKit.** Trabaja en la rama `main`, solo dentro de `ios/KitchenKit/` y `docs/backup-format.md`.

**Antes de escribir, lee completos:**
- `GEMINI.md`, sobre todo la sección "Integridad de los datos". **Manda sobre este spec.**
- `docs/agy/_inventario.md`: el contrato. Los nombres de tipos, campos, funciones y parámetros de ese archivo son **obligatorios y exactos**, porque tres bloques de pantallas los van a usar sin poder preguntarte. Si algo del contrato no se puede hacer como está escrito, detente y pregunta; no lo cambies.
- `docs/backup-format.md`.
- En `ios/KitchenKit/Sources/KitchenDomain/`: `Entities.swift`, `KitchenData.swift`, `Rules/SoftDelete.swift`, `Rules/MutationContext.swift` (la convención de las reglas está en su comentario), `Costing/DomainError.swift`, `Costing/CostingMath.swift`, `Costing/CostingIndex.swift` (sobre todo `convertToBase`, `convertBetweenBaseUnits`, `computeIngredientLineCost`, `computeSubrecipeUnroundedCost`, `computePriceStaleness` y `latestPriceByPresentation`), `Rules/SalesQueries.swift` (`batchNeeds(for:)` y `BatchNeed`), `Rules/CatalogRules.swift` (`createPresentation` y `addPrice`) y `Rules/ExpenseRules.swift` (`createExpense`).
- En `ios/KitchenKit/Tests/KitchenDomainTests/`: `FrozenBackupTests.swift`, `Fixtures/backup_v1_2026-11-13.json`, `PackRulesTests.swift` y `SalesQueriesTests.swift`, para copiar el estilo de las pruebas (Swift Testing, `MutationContext` con hora e ids fijos, datos armados en la prueba).

**Alcance cerrado. Solo estos archivos:**
- `Sources/KitchenDomain/Entities.swift`: solo **agregar** dos campos opcionales a `Ingredient` y los tipos nuevos `StockMovementKind` y `StockMovement`.
- `Sources/KitchenDomain/KitchenData.swift`: solo **agregar** la lista `stockMovements`.
- `Sources/KitchenDomain/Rules/SoftDelete.swift`: solo agregar `extension StockMovement: SoftDeletable {}`.
- `Sources/KitchenDomain/Costing/CostingIndex.swift`: solo el factor de merma en `computeIngredientLineCost` (punto 3).
- Nuevos: `Sources/KitchenDomain/Rules/InventoryRules.swift`, `Sources/KitchenDomain/Rules/InventoryQueries.swift`, `Sources/KitchenDomain/Rules/ShoppingRules.swift`.
- Nuevas pruebas: `Tests/KitchenDomainTests/InventoryRulesTests.swift`, `Tests/KitchenDomainTests/ShoppingTests.swift`, `Tests/KitchenDomainTests/WasteCostingTests.swift`.
- Nuevo respaldo congelado: `Tests/KitchenDomainTests/Fixtures/backup_v1_2026-11-27.json`. En `FrozenBackupTests.swift` solo **agregar** una prueba nueva para ese archivo; no cambies las que ya hay.
- `docs/backup-format.md`: solo agregar la descripción de los campos y la lista nuevos.

**Lo que ya existe y no cambia:** todo campo, `CodingKeys`, estrategia de llaves y fechas, `schema_version` (sigue en 1), `Fixtures/backup_v1_2026-11-13.json` y `Fixtures/costing_cases.json` (no se editan), todas las reglas y consultas que ya existen con sus firmas y mensajes, `RecipeCostLine` y `RecipeCost` (no les agregues campos), y todas las pruebas existentes.

**Requisitos.**

1. **Formato (`Entities.swift`, `KitchenData.swift`).**
   - En `Ingredient` agrega `public var wastePercent: Int?` y `public var minStock: String?`, después de `referenceIds`, con comentario de una línea cada uno (qué es, rango, nulo = …). Agrégalos al `init` como parámetros con valor por defecto `nil`, justo después de `referenceIds`, para que cualquier llamada que ya existe siga compilando igual.
   - `StockMovementKind` y `StockMovement` exactamente como en `_inventario.md` ("Modelo de datos"). `StockMovementKind` es un `struct` con `public let rawValue: String`, `init(rawValue:)` y las cinco constantes estáticas. Su `Codable` es el que Swift da por `RawRepresentable` de `String`: debe guardar y leer el texto tal cual, y un texto desconocido (por ejemplo "future_kind") debe leerse sin error y volver a escribirse igual. `StockMovement` lleva `init` público con todos los campos y `nil` por defecto en los opcionales, igual que las demás entidades.
   - En `KitchenData`: `public var stockMovements: [StockMovement]`, parámetro del `init` con `[]` por defecto (al final, después de `references`), su caso en `CodingKeys` (agrégalo al final de la segunda línea de casos) y su lectura tolerante con `decodeIfPresent ... ?? []`, igual que `references`.
   - `docs/backup-format.md`: en el bloque del documento, agrega `waste_percent` y `min_stock` a `ingredients` con un comentario como los de K5 y K6, y la lista `stock_movements` con sus campos y una nota breve: `quantity` con signo en la base_unit; tipos `purchase`, `order_use`, `external_use`, `waste` y `count`; lo que tienes = suma de los activos.

2. **Respaldo congelado nuevo** `Fixtures/backup_v1_2026-11-27.json`: un documento completo, **escrito a mano** con datos inventados (nada real), en el formato del de 2026-11-13 (snake_case, fechas con milisegundos y `Z`, cantidades como texto). Debe tener al menos: un ingrediente con `waste_percent` 15 y `min_stock` "2000"; otro sin esos campos; una marca con precio; una receta; un pedido; un gasto; y un movimiento de cada tipo, incluido uno borrado y uno con `kind` "future_kind". Prueba nueva en `FrozenBackupTests.swift` ("El respaldo del 2026-11-27 conserva sus datos clave"): se lee, `wastePercent` 15, `minStock` "2000", la cantidad de movimientos, el borrado sigue con `deletedAt`, el de "future_kind" conserva su `rawValue`. La prueba de ida y vuelta que ya existe lo recorre sola.

3. **Merma en el costeo (`CostingIndex.computeIngredientLineCost`).** Después de calcular `unroundedCost`, si `ingredient.wastePercent` está entre 1 y 90, multiplícalo por 100 ÷ (100 − w) con `Decimal` (sin `Double`). Fuera de ese rango o nulo, sin cambio. No toques `quantityInBase` ni nada más. Con esto el costo de recetas, subrecetas, versiones, tablero y pedidos nuevos ya incluye la merma; los pedidos guardados conservan su `unitCostCentsSnapshot` (no se recalculan).

4. **`InventoryRules.swift`**: escrituras del contrato. Para todas:
   - El ingrediente debe existir y estar activo; si no, `DomainError.notFound` con "Ingrediente no encontrado".
   - Las cantidades se leen con `Qty.decimal`, se convierten con `costingIndex().convertToBase(quantity:unitId:ingredient:)` y se guardan con `Qty.text`. Si no es un número, `invalidValue` con "Escribe una cantidad válida". Un error de conversión pasa tal cual.
   - `note`: se quitan espacios de los lados; vacía = nulo; más de 200 caracteres = `invalidValue` "La nota no puede tener más de 200 caracteres".
   - `occurredAt` nulo = `ctx.now`. Los movimientos se crean con `id = ctx.newId()` y `createdAt = updatedAt = ctx.now`.

   Reglas:
   - `setInventorySettings(ingredientId: String, wastePercent: Int?, minStock: String?, minStockUnitId: String? = nil, ctx:)`: `wastePercent` nulo o 0 deja nulo; fuera de 1…90, `invalidValue` "La merma debe ser entre 1% y 90%". `minStock` nulo, vacío o 0 deja nulo; negativo, `invalidValue` "El mínimo no puede ser negativo"; si no, se convierte a la base y se guarda. Actualiza `updatedAt`. Devuelve el ingrediente.
   - `recordPurchase(ingredientId: String, presentationId: String? = nil, packages: Int? = nil, quantity: String? = nil, unitId: String? = nil, totalCents: Int? = nil, occurredAt: Date? = nil, note: String? = nil, ctx:)`:
     - Con `presentationId`: la marca debe estar activa y ser de ese ingrediente (si no, `invalidReference` "Esa marca no es de este ingrediente"); `packages` entre 1 y 10 000 (si no, `invalidValue` "Los paquetes deben ser entre 1 y 10,000"); cantidad = paquetes × `packageQuantity`; guarda `presentationId` y `packages`.
     - Sin `presentationId`: `quantity` obligatoria y mayor que cero.
     - `totalCents` negativo = `invalidValue` "El total no puede ser negativo". Tipo `.purchase`, cantidad positiva.
   - `recordStockOut(ingredientId: String, kind: StockMovementKind, quantity: String, unitId: String? = nil, occurredAt: Date? = nil, note: String? = nil, ctx:)`: `kind` solo `.externalUse` o `.waste` (si no, `invalidValue` "Tipo de salida no válido"). La cantidad debe ser mayor que cero y se guarda **negativa**. No valida contra lo que tienes: el inventario puede quedar negativo.
   - `recordCount(ingredientId: String, counted: String, unitId: String? = nil, occurredAt: Date? = nil, note: String? = nil, ctx:)`: `counted` ≥ 0 (negativo = `invalidValue` "Lo contado no puede ser negativo"). Guarda `countedQuantity` = lo contado en base y `quantity` = contado − `stockOnHand` antes del conteo (puede ser 0 o negativo). Tipo `.count`.
   - `deleteStockMovement(id: String, ctx:)`: activo o `notFound` "Movimiento no encontrado"; `deletedAt = updatedAt = ctx.now`.
   - `consumeOrderStock(orderId: String, ctx:)`: el pedido activo o `notFound` "Pedido no encontrado". Si `hasConsumedStock(orderId:)`, `invalidValue` "Este pedido ya descontó sus ingredientes". Crea un movimiento `.orderUse` por cada `IngredientNeed` de `orderStockPreview(orderId:)`, con `quantity` = −`gross`, `orderId` y `occurredAt = ctx.now`. Si la lista está vacía, no crea nada y devuelve `[]` (sin error).
   - `returnOrderStock(orderId: String, ctx:)`: marca como borrados todos los movimientos `.orderUse` activos de ese pedido y devuelve cuántos. Si no hay, devuelve 0. No valida el estado del pedido.

5. **`InventoryQueries.swift`**: consultas del contrato, todas ignorando lo borrado.
   - `stockOnHand(ingredientId:) -> Decimal`: suma de `quantity` de sus movimientos activos (0 si no hay).
   - `isTracked(ingredientId:) -> Bool`: la definición de `_inventario.md`.
   - `inventoryList(now: Date = Date()) -> [IngredientStock]`: un elemento por ingrediente activo, ordenado: primero los que están bajo el mínimo, luego los que llevan inventario, luego los demás; dentro de cada grupo, por nombre sin distinguir mayúsculas ni acentos. `isBelowMin` = tiene mínimo y `onHand` < mínimo. `lastCountAt` = `occurredAt` del conteo activo más reciente; `lastMovementAt` = el del movimiento activo más reciente.
   - `lowStockIngredients(now:)`: los de `inventoryList` con `isBelowMin`.
   - `stockHistory(ingredientId:)`: sus movimientos activos, del más reciente al más viejo (`occurredAt`, luego `createdAt`).
   - `hasConsumedStock(orderId:)`: existe al menos un `.orderUse` activo con ese `orderId`.
   - `ingredientNeeds(for orders: [Order]) -> IngredientNeeds`: usa `batchNeeds(for:)` para tener las tandas completas por receta y abre cada receta como dice "Fórmulas" en `_inventario.md`. Líneas de ingrediente: cantidad en base con `convertToBase`. Líneas de subreceta: lo que usa en la unidad de rendimiento de la subreceta con `convertBetweenBaseUnits(quantity:unitId:targetBaseUnit:)`, ÷ su `yieldQuantity`, y esa proporción multiplica todo lo de la subreceta (recursivo, máximo 10 niveles; más allá, o si la subreceta no existe o no está activa, va a `unresolved`). Ingrediente borrado o conversión que falla → `unresolved` con el `detail` del error y se sigue con lo demás (nunca lanza). Suma por ingrediente; `gross` = `usable` × factor de merma. Cantidades en texto con `Qty.text`, redondeadas a 4 decimales (`NSDecimalRound`, `.plain`) solo al convertir a texto.
   - `orderStockPreview(orderId:) -> [IngredientNeed]`: `ingredientNeeds(for: [ese pedido]).items` filtrado a los que `isTracked`. Pedido inexistente = `[]`.
   - `orderShortages(orderId:) -> [ShoppingItem]`: los `ShoppingItem` de `shoppingList(for: [ese pedido])` aplanados (todas las tiendas), ordenados por nombre. Si el pedido ya descontó, `[]`.
   - `priceComparison(ingredientId:now:) -> [StorePrice]`: una entrada por marca activa del ingrediente con precio (`latestPriceByPresentation`), ordenadas por `pricePerBaseUnit` de menor a mayor; empate, la de precio más reciente. `pricePerBaseUnit` = `priceCents` ÷ `packageQuantity` con 4 decimales; marcas con `packageQuantity` cero o inválida se omiten. `supplierName` del proveedor activo, si hay. `isStale` y `ageDays` con `computePriceStaleness(priceAt:now:)`.

6. **`ShoppingRules.swift`.**
   - `shoppingCandidateOrders(from: Date, to: Date) -> [Order]`: como dice el contrato; el rango incluye los dos extremos.
   - `shoppingList(for orders: [Order], now: Date = Date()) -> ShoppingList`:
     - Ignora los pedidos que ya descontaron (`hasConsumedStock`) y los que no están activos. Calcula `ingredientNeeds(for:)` con los demás.
     - Por cada necesidad: `onHand` = máximo(`stockOnHand`, 0) si `isTracked`, si no 0; `missing` = `gross` − `onHand`. Si `missing` ≤ 0, va a `covered`.
     - Si falta: las opciones (`PurchaseOption`) salen de `priceComparison`, con `packages` = `missing` ÷ `packageQuantity` redondeado hacia arriba (mínimo 1), `totalCents` = paquetes × `priceCents`, `coveredQuantity` y `leftover`. Se ordenan por `totalCents` y luego `pricePerBaseUnit`. `suggested` = la primera; `cheapestPerUnitId` = la de menor `pricePerBaseUnit`.
     - Agrupa por la tienda (`supplierId`) de `suggested`. Sin `supplierId` va a "Sin tienda" (id "none"); sin ninguna opción con precio, a "Sin precio registrado" (id "no-price"). Orden de grupos y de totales como en el contrato; dentro de cada grupo, por nombre de ingrediente.
   - `completeShoppingTrip(purchases: [ShoppingPurchaseDraft], spentAt: Date? = nil, ctx:) -> ShoppingTripResult`, todo sobre **una sola copia** (si cualquier compra falla, nada se guarda):
     - Lista vacía = `invalidValue` "No hay compras que guardar". Cada compra lleva exactamente uno de `presentationId` o `newBrand` (si no, `invalidValue` "Elige una marca o agrega una nueva"); `packages` 1…10 000; `packagePriceCents` ≥ 0.
     - Con `newBrand`: crea la marca con `createPresentation` (todos los campos de `NewBrandDraft`, sin `priceCents`) y la agrega a `createdPresentations`.
     - Por cada compra: `addPrice(presentationId:priceCents: packagePriceCents, recordedAt: spentAt ?? ctx.now, note: "Compra", ctx:)`, y un movimiento con `recordPurchase` (marca, paquetes, `totalCents` = paquetes × `packagePriceCents`, `occurredAt` = `spentAt ?? ctx.now`).
     - Agrupa las compras por `supplierId` de su marca (nulo = un grupo aparte). Por cada grupo con total > 0, un gasto con `createExpense(description:amountCents:spentAt:category:supplierId:ctx:)`: descripción "Compra de ingredientes · <nombre de la tienda>" (sin tienda: "Compra de ingredientes"), categoría "Ingredientes", `supplierId` del grupo. Después pon el `expenseId` de ese gasto en los movimientos del grupo, en la misma copia y antes de guardar.
     - Devuelve todo lo creado.
   - `recipeCostChanges(comparedTo previous: KitchenData, now: Date = Date()) -> [RecipeCostChange]`: por cada receta activa en `self`, `batchCostCents` de `calculateRecipeCost(recipeId:now:)` en `previous` y en `self`. Solo las que cambiaron y se pudieron calcular en las dos (si una lanza, se omite). Ordenadas por la diferencia absoluta, de mayor a menor.

7. **Pruebas** (Swift Testing, `MutationContext` con hora fija e ids en secuencia, datos armados en cada prueba; nada de datos reales):
   - `WasteCostingTests.swift`: una receta con 1000 g de un ingrediente a $30 el kilo cuesta $30; con merma 25%, $40; con merma 0 o nula, $30. La subreceta que usa ese ingrediente también sube. `quantityInBase` de la línea no cambia. `setInventorySettings` con 91, con -1 y con 0 (este último queda nulo).
   - `InventoryRulesTests.swift`:
     - Compra con marca de 1000 g × 2 paquetes = +2000.
     - Compra sin marca de 0.5 `sys.kg` = +500.
     - Consumo de fuera de 250 g = −250; merma de 100 g = −100; `stockOnHand` = 2150.
     - Conteo de 2000: guarda −150 y `countedQuantity` "2000"; un segundo conteo igual guarda 0.
     - Borrar un movimiento lo saca de la suma.
     - Marca de otro ingrediente da error. `recordStockOut` con `.purchase` da error.
     - `isTracked`: con solo un `orderUse` es falso; con mínimo, verdadero.
     - `inventoryList`: orden, y `isBelowMin`.
     - `consumeOrderStock`: pedido de 2 tandas de una receta con subreceta y un ingrediente con merma → movimientos con los `gross` correctos y solo para ingredientes con inventario; la segunda llamada da error; `returnOrderStock` devuelve el número y la suma vuelve a lo de antes.
     - Ida y vuelta por `KitchenCoding` de un `StockMovement` con kind "future_kind".
   - `ShoppingTests.swift`:
     - `ingredientNeeds` con pedido por unidades que no llena una tanda: usa tandas completas.
     - Subreceta al 50% de su rendimiento. Línea con taza sin equivalencia: va a `unresolved` y lo demás sigue.
     - `shoppingList`: falta 1200 g, con marca A de 1 kg a $30 y marca B de 5 kg a $100. Sugerida: A × 2 = $60. `cheapestPerUnitId` = B.
     - Lo que ya alcanza va a `covered`; el pedido que ya descontó no cuenta; sin precio va a "no-price"; los grupos están ordenados.
     - `shoppingCandidateOrders`: estados y rango.
     - `completeShoppingTrip` con dos tiendas y una marca nueva: precios nuevos con `recordedAt`, movimientos con `expenseId`, dos gastos con sus totales y categoría, y la marca creada.
     - `completeShoppingTrip` con una compra inválida a la mitad no cambia nada (compara `KitchenData` antes y después).
     - `recipeCostChanges` después de subir un precio.
     - `priceComparison` con un precio viejo.

**Criterios de aceptación.**
1. Desde `ios/KitchenKit/`, `swift test` pasa sin advertencias nuevas: las pruebas que ya existen (incluidas `FrozenBackupTests` y los casos de `costing_cases.json`) más las tuyas. Ninguna prueba existente cambió.
2. `git status` solo muestra los archivos del alcance. El diff de `Entities.swift` y `KitchenData.swift` es **solo agregar** (ni una línea existente cambia de significado). `schema_version` sigue en 1.
3. Cada tipo, función y parámetro público de `_inventario.md` existe con ese nombre y esa forma (son el contrato de I46, I47 e I48).
4. Nada en este bloque reescribe datos guardados por su cuenta: solo las reglas llamadas explícitamente crean movimientos, precios, gastos o marcas.

Si algo choca con el alcance o con el contrato (una prueba, un tipo, una firma, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otro agente puede estar trabajando).

### FIN DEL PROMPT PARA GEMINI
