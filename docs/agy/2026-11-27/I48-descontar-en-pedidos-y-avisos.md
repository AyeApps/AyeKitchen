Bloque I48. Rama `main`. Espera a que Claude audite K10. Corre en paralelo con I46 e I47 (alcances separados). Descontar ingredientes al pasar un pedido a "en proceso" preguntando antes, regresarlos si se cancela o se borra, "¿Te alcanza?" en el detalle del pedido y el aviso de mínimo en Inicio. Claude no dejó esqueleto: KitchenKit ya tiene todo (K10) con los nombres de `docs/agy/_inventario.md`.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I48 de AyeKitchen: inventario en pedidos y aviso de mínimo en Inicio (iOS).** Trabaja en la rama `main`.

**Antes de escribir, lee completos:**
- `GEMINI.md`: "Integridad de los datos" y "Reglas de iOS". No compilas la app ni abres el simulador; revisa tu código a mano. Claude compila al auditar.
- `docs/agy/_pantallas-locales.md`.
- `docs/agy/_inventario.md` (decisiones 2 y 5, la definición de "ingrediente con inventario" y la API). **Lee también las firmas reales** en `ios/KitchenKit/Sources/KitchenDomain/Rules/InventoryRules.swift` (`consumeOrderStock` y `returnOrderStock`) e `InventoryQueries.swift` (`hasConsumedStock`, `orderStockPreview`, `orderShortages` y `lowStockIngredients`). Si alguna no coincide con el contrato, detente y pregunta.
- En `ios/aye-kitchen/aye-kitchen/`:
  - `Features/Orders/OrderDetailModel.swift` y `Features/Orders/OrderDetailView.swift` completos: `statusMenu`, el `Menu` del toolbar, los dos `confirmationDialog`, `batchNeedsSection` y `batchNeedRow`.
  - `Features/Home/HomeModel.swift` (`recalculate`, `hasReviewItems`) y `Features/Home/HomeView.swift` (`toReviewSection`, `warningIconSquare`).
  - En `Design/`: `Containers.swift` (`RowGroup`), `Chip.swift`, `Motion.swift`.
  - `Core/Format/Quantity.swift`.

**Alcance cerrado. Solo:**
- `Features/Orders/OrderDetailModel.swift` y `Features/Orders/OrderDetailView.swift`.
- `Features/Home/HomeModel.swift` y `Features/Home/HomeView.swift`.
- No toques `Core/`, `App/`, `Design/`, `ios/KitchenKit/`, `PreviewData.swift`, `project.pbxproj`, ni `Catalog/`, `Shopping/`, `Recipes/`, `Orders/OrdersView.swift` u `Orders/OrderForm*` (otros bloques trabajan ahí).

**Lo que ya existe y no cambia:**
- Las secciones del detalle del pedido, sus textos y su orden. Solo se agrega una sección.
- Los cambios de estado a "Entregado" y los que no involucran inventario se comportan exactamente como hoy.
- El "Por revisar" de Inicio con recetas sin precio y precios viejos.
- `updateOrder` y las demás reglas.

**Requisitos.**

1. **`OrderDetailModel`: lógica de inventario.** Agrega:
   - `var hasConsumedStock: Bool` (`store.data.hasConsumedStock(orderId:)`).
   - `var stockPreview: [IngredientNeed]` (`orderStockPreview(orderId:)`).
   - `var shortages: [ShoppingItem]` (`orderShortages(orderId:)`).
   - Un enum `StockPrompt: Identifiable` con `.consume(OrderStatus)` y `.giveBack(OrderStatus)`, y `var pendingStockPrompt: StockPrompt?`.

   Funciones nuevas:
   - **`requestStatus(_ newStatus: OrderStatus)`** decide:
     - `newStatus == .enProceso`, el estado actual no es `.enProceso`, `!hasConsumedStock` y `stockPreview` no está vacío → `pendingStockPrompt = .consume(newStatus)` y **no** cambia nada todavía.
     - `newStatus` es `.cancelado` o `.pendiente` y `hasConsumedStock` → `pendingStockPrompt = .giveBack(newStatus)`.
     - Cualquier otro caso → `updateStatus(newStatus)` como hoy.
   - **`updateStatus(_:consume:giveBack:)`**, en **un solo** `store.mutate`: `updateOrder(id:status:ctx:)`; si `consume`, después `consumeOrderStock(orderId:ctx:)`; si `giveBack`, después `returnOrderStock(orderId:ctx:)`. Si algo lanza, no se guarda nada (así funciona `mutate`) y se muestra `errorMessage` como hoy. La firma vieja `updateStatus(_:)` queda y llama a la nueva con los dos en falso.
   - **`consumeStockNow()`** y **`giveBackStockNow()`**: solo `consumeOrderStock` o `returnOrderStock`, sin cambiar el estado. Son para el menú.
   - **`deleteOrder(giveBack: Bool)`**: con `giveBack`, `returnOrderStock` y `deleteOrder` en el mismo `mutate`. La firma vieja `deleteOrder()` queda y llama con `false`.

2. **`statusMenu`:** cada botón llama a `model.requestStatus(status)` en lugar de `updateStatus`, con la misma animación y el mismo `onOrderUpdated?` que hoy.

3. **Diálogo de descontar** (`confirmationDialog` atado a `pendingStockPrompt` en el caso `.consume`):
   - Título: "¿Descontar ingredientes del inventario?".
   - Mensaje: las primeras 5 líneas de `stockPreview`, "Harina 1,176 g", con `Quantity.format(gross)` + unidad base, una por renglón. Si hay más, "y N más". Al final, "Solo de los ingredientes en los que llevas inventario."
   - Botones:
     - "Descontar y pasar a En proceso": `updateStatus(status, consume: true, giveBack: false)`.
     - "Solo cambiar el estado": `updateStatus(status)`.
     - "Cancelar" (rol cancelar): no cambia nada.
   - Después de cualquiera, `pendingStockPrompt = nil` y `onOrderUpdated?` con el pedido nuevo.

4. **Diálogo de regresar** (caso `.giveBack`):
   - Título: "¿Regresar los ingredientes al inventario?".
   - Mensaje: "Este pedido ya descontó sus ingredientes. Si no los usaste, regrésalos."
   - Botones:
     - "Regresar ingredientes": `updateStatus(status, consume: false, giveBack: true)`.
     - "No, ya los usé": solo `updateStatus(status)`.
     - "Cancelar".

5. **Menú del toolbar** (el `Menu` de "Opciones del pedido"), entre "Editar pedido" y "Borrar pedido":
   - Si `hasConsumedStock`: "Regresar ingredientes al inventario" (`arrow.uturn.backward`), que llama a `giveBackStockNow()`.
   - Si no, y `stockPreview` no está vacío y el estado no es `.cancelado`: "Descontar ingredientes" (`minus.circle`), que llama a `consumeStockNow()`.

6. **Borrar pedido:** si `hasConsumedStock`, el diálogo que ya existe agrega a su mensaje " Los ingredientes que descontó se regresan al inventario." y su botón llama a `deleteOrder(giveBack: true)`. Sin inventario descontado, todo exactamente como hoy.

7. **Sección "Inventario"** en el detalle, justo después de `batchNeedsSection` (`stockSection(order:)`, con el estilo de `batchNeedsSection`: `sectionTitleStyle()` y `RowGroup`). Solo si el pedido no está cancelado y sus recetas usan algún ingrediente (`ingredientNeeds(for: [order]).items` no vacío; calcúlalo en el Model):
   - Si `hasConsumedStock`: una fila con `checkmark.circle` (tono de éxito) y "Ingredientes descontados del inventario".
   - Si no, con los `shortages` que tienen `isTracked`: fila por cada uno, "Harina: te faltan 1,200 g" (`missing`) con `warningIconSquare` (o el mismo ícono de advertencia que usa la sección; si es privado de `HomeView`, usa `Image(systemName: "exclamationmark.triangle")` con `.warningText`).
   - Sin faltantes de esos: una fila "Te alcanza con lo que tienes" con `checkmark.circle`.
   - Los `shortages` con `isTracked` falso no se listan: una fila en gris, "N ingredientes sin inventario (no sabemos si te alcanzan)", solo si hay.
   - Título de la sección: "¿Te alcanza?" (si ya descontó: "Inventario").

8. **Inicio: aviso de mínimo.**
   - En `HomeModel`: `private(set) var lowStock: [IngredientStock] = []`, que se llena en `recalculate()` con `store.data.lowStockIngredients(now:)`. `hasReviewItems` también es verdadero si `lowStock` no está vacío.
   - En `toReviewSection`, **después** de las filas de precios viejos, hasta 3 filas de `lowStock` con el mismo diseño que las otras (ícono de advertencia, título y subtítulo):
     - Título: el nombre del ingrediente.
     - Subtítulo: "Tienes 500 g · mínimo 2,000 g" (`onHand` negativo se muestra como 0).
     - `NavigationLink` a `IngredientDetailView(ingredientId:store:)`.
   - Si hay más de 3: una fila "N ingredientes más bajo el mínimo" sin navegación, con el estilo de "Ver todas en Recetas".

9. **Accesibilidad y movimiento:**
   - Los diálogos son `confirmationDialog` del sistema.
   - La sección nueva se anima con `Motion.animation(Motion.content, reduceMotion:)` cuando cambia el estado.
   - Las filas tienen `accessibilityLabel` completo ("Harina, te faltan 1,200 gramos").
   - Todo debe leerse con letra AX3.

10. **Previews:** no puedes tocar `PreviewData.swift`. Agrega un preview del detalle con un pedido que ya descontó y otro con faltantes. Arma los datos con las reglas de KitchenKit sobre `PreviewData` (`recordCount`, `setInventorySettings`, `consumeOrderStock`) y usa `LocalStore.preview(data)`. Los previews de Inicio que ya existen no se tocan; agrega uno con un ingrediente bajo el mínimo.

**Criterios de aceptación.**
1. `git status` solo muestra los 4 archivos del alcance.
2. Cambiar de estado sin inventario de por medio funciona igual que antes, sin diálogos.
3. Ambos extremos de cada cable existen:
   - `statusMenu` → `requestStatus` → diálogo → `updateStatus(_:consume:giveBack:)` → reglas de K10 en un solo `mutate`.
   - Menú → `consumeStockNow` / `giveBackStockNow`.
   - Borrar → `deleteOrder(giveBack:)`.
   - Inicio → `lowStockIngredients`.
4. Nada se descuenta ni se regresa sin que la persona lo elija en un diálogo o en el menú. Nada se calcula en la pantalla: faltantes, vista previa y mínimos salen de K10.

Si algo choca con el alcance o con el contrato (un tipo, una firma, un `private` que necesitas), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en `Catalog/`, `Shopping/` y `Orders/OrdersView.swift`).

### FIN DEL PROMPT PARA GEMINI
