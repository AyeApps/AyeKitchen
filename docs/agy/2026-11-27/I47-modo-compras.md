Bloque I47. Rama `main`. Espera a que Claude audite K10. Corre en paralelo con I46 e I48 (alcances separados). Modo compras: elegir pedidos, lista de lo que falta agrupada por tienda con la sugerencia más barata, palomear pidiendo el precio real y, al terminar, guardar precios, inventario y gastos en Finanzas, y enseñar qué recetas cambiaron de costo. Claude no dejó esqueleto: KitchenKit ya tiene todo (K10) con los nombres de `docs/agy/_inventario.md`. Única excepción a "no tocar Core": una línea en `DraftStore.Kind`.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I47 de AyeKitchen: lista de compras y modo compras (iOS).** Trabaja en la rama `main`.

**Antes de escribir, lee completos:**
- `GEMINI.md`: "Integridad de los datos" y "Reglas de iOS". No compilas la app ni abres el simulador; revisa tu código a mano. Claude compila al auditar.
- `docs/agy/_pantallas-locales.md`.
- `docs/agy/_inventario.md` (decisiones 3 y 4, "Fórmulas" y la API). **Lee también las firmas reales** en `ios/KitchenKit/Sources/KitchenDomain/Rules/ShoppingRules.swift` e `InventoryQueries.swift`. Si alguna no coincide con el contrato, detente y pregunta.
- En `ios/aye-kitchen/aye-kitchen/`:
  - `Core/Local/DraftStore.swift`: el comentario completo, `Key.new`, `load`, `save` y `discard`.
  - `Core/Local/LocalStore.swift`: `mutate`, `data` y `revision`.
  - `Features/Orders/OrdersView.swift`: su toolbar.
  - `Features/Catalog/RecordPriceModel.swift`: `parsePriceCents`, para leer precios.
  - `Features/Recipes/RecipeLineModel.swift`: `primaryUnits`, cómo se arman las unidades compatibles.
  - `Features/Orders/CurrencyMath.swift`: `OrderDateFormatter` y fechas.
  - En `Design/`: `Buttons.swift`, `Chip.swift`, `Containers.swift`, `Motion.swift`, `DraftRestoredBanner.swift` y `KeyboardDismiss.swift`.
  - `Core/Format/`: `Quantity`, `Money.format` y `Money.formatPerUnit(costPerBaseUnit:baseUnit:)` (recibe centavos por unidad base = `StorePrice.pricePerBaseUnit`).

**Alcance cerrado:**
- Nuevos, en `ios/aye-kitchen/aye-kitchen/Features/Shopping/`: `ShoppingModel.swift`, `ShoppingSetupView.swift`, `ShoppingListView.swift`, `PurchaseEntrySheet.swift`, `ShoppingSummarySheet.swift` y `ShoppingResultView.swift`.
- `Features/Orders/OrdersView.swift`: solo agregar el botón del toolbar y su `.sheet`.
- `Core/Local/DraftStore.swift`: solo agregar `shopping` a `enum Kind` (queda `case ingredient, recipe, order, customer, shopping`). Nada más en ese archivo.
- No toques `App/`, `Design/`, `ios/KitchenKit/`, `PreviewData.swift`, `project.pbxproj`, ni `Catalog/`, `Home/`, `Recipes/` o `Orders/OrderDetail*` (otros bloques trabajan ahí).

**Lo que ya existe y no cambia:** el botón "Clientes" y el "+" de Pedidos, y todas las reglas de KitchenKit. Esta pantalla **no** agrega cosas sueltas a la lista: solo lo que piden los pedidos (decisión del usuario).

**Requisitos.**

1. **Entrada.** En el `.toolbar` de `OrdersView`, un `ToolbarItem(placement: .topBarTrailing)` nuevo, **antes** del `AddToolbarButton`, con un botón `Image(systemName: "cart")` y `accessibilityLabel("Lista de compras")`. Abre `ShoppingSetupView(store: model.store)` en `.sheet` con `.presentationDetents([.large])`.

2. **`ShoppingModel`** (`@Observable`, `store: LocalStore = .shared`). Es uno solo, compartido por todas las pantallas del flujo dentro de la hoja (se pasa a cada una). Guarda:
   - `rangeChoice`: enum `Codable` con `.week` (7 días), `.twoWeeks` (14) y `.custom`.
   - `selectedOrderIds: [String]`.
   - `purchases: [String: ShoppingPurchaseDraft]`, por `ingredientId`.
   - `startedAt: Date`.

   Calcula, una vez por `store.revision` y cada vez que cambian los pedidos elegidos:
   - `candidateOrders` = `shoppingCandidateOrders(from: inicio de hoy, to: fin del día de hoy + 7 o 14 días)`, con el calendario en `store.data.settings.timezone`. En `.custom`, el rango es de hoy a 60 días.
   - `list` = `shoppingList(for: pedidos elegidos, now:)`.

   **Borrador** (`struct ShoppingTripDraft: Codable` con esos cuatro campos):
   - Se guarda con `DraftStore.shared.save(_:for: .new(.shopping))` cada vez que se palomea o se quita algo, y al pasar a segundo plano.
   - Se borra con `discard` al terminar con éxito o al tocar "Empezar de nuevo".
   - Al abrir, si hay borrador, se restaura y se muestra `DraftRestoredBanner(savedAt:onDiscard:)`. Al restaurar, los `orderId` que ya no existan, estén borrados o ya hayan descontado inventario se quitan, y las compras de marcas borradas se quitan.

3. **`ShoppingSetupView`**: título "Lista de compras", Cancelar a la izquierda.
   - Arriba, un `Picker` segmentado: "7 días", "14 días" y "Elegir".
   - Debajo, la lista de `candidateOrders` con un interruptor por pedido. Cada fila muestra el cliente, la fecha de entrega (`OrderDateFormatter`) y los productos ("2 × Pastel de chocolate").
   - En 7 y 14 días todos empiezan prendidos. En "Elegir" empiezan apagados y se muestran los próximos 60 días.
   - Sin pedidos: `ContentUnavailableView` "No hay pedidos por surtir" con el texto "Aquí salen los pedidos pendientes o en proceso que aún no descuentan inventario."
   - Botón primario abajo, "Ver lo que falta (N pedidos)", deshabilitado con 0. Navega a `ShoppingListView` con `NavigationLink`/`navigationDestination` dentro del mismo `NavigationStack`.

4. **`ShoppingListView`**: título "Lo que falta".
   - **Arriba:** "Gasto estimado: $1,240.00" (`list.estimatedTotalCents`) y, en gris, "Según tus últimos precios. Al palomear te pedimos el precio real."
   - **Avisos:** si `list.unresolved` no está vacío, una tarjeta con tono de advertencia, "No pudimos calcular algunas cosas", y una línea por cada una ("Pastel de chocolate · Harina: Define cuántos g tiene 1 taza de Harina").
   - **Una sección por `list.groups`**, con encabezado = `title` y total del grupo.
     - Fila de cada `ShoppingItem`: círculo para palomear (`checkmark.circle.fill` si hay compra en `purchases`), nombre y "Te faltan 1,200 g" (`Quantity.format(missing)` + unidad base).
     - Si `wastePercent`, agrega " (incluye 15% de merma)".
     - En gris: "Para: Pastel, Galletas" (`recipeNames`).
     - La sugerencia: "2 × Selecta 1,000 g · $60.00" (paquetes × marca, `coveredQuantity`, `totalCents`). Si `price.isStale`, `Chip` "Precio viejo" (`.warning`).
     - Si `cheapestPerUnitId` es de otra opción, una línea con ícono `tag`: "Más barato por kilo: Kirkland en Costco ($20 el kg), pero compras de más". Usa `Money.formatPerUnit` y el `leftover` de esa opción.
     - En el grupo "Sin precio registrado": "Aún no tienes precio. Al comprarlo lo guardamos."
   - Ya palomeado, la fila muestra lo capturado ("Compraste 2 × Selecta a $32.00 = $64.00") con el texto en gris y el círculo lleno.
   - Tocar la fila abre `PurchaseEntrySheet`. Deslizar en una fila palomeada ofrece "Quitar del carrito".
   - **Compras sin fila:** las compras de `purchases` cuyo ingrediente ya no está en la lista (porque ya alcanza) se muestran en una sección final "En el carrito" para que no se pierdan.
   - **"Ya lo tienes"**: `list.covered` en una sección plegable (`DisclosureGroup`), con fila "Harina: necesitas 800 g, tienes 1,500 g".
   - **Barra inferior fija** (`safeAreaInset(edge: .bottom)`): botón primario "Terminar compra (N)", deshabilitado con 0, que abre `ShoppingSummarySheet`. A su lado, un botón secundario "Empezar de nuevo" con confirmación.

5. **`PurchaseEntrySheet`** (`NavigationStack`, Cancelar / "Al carrito", `.keyboardDismissable()`). Recibe el `ShoppingItem` y el modelo; si ya hay compra, la carga para editar.
   - **Marca:** `Picker` con las opciones del item (`options`, la sugerida primero) más las demás marcas activas del ingrediente sin precio (de `store.data.presentations`), y al final "Otra marca…".
   - **"Otra marca…"** muestra, en la misma hoja:
     - "Marca" (texto, obligatorio).
     - "Tienda": un `Picker` con las tiendas existentes (`store.data.activeSuppliers(now:)`) más "Sin tienda". **No** se crean tiendas aquí, porque `NewBrandDraft` solo lleva `supplierId`; en el pie: "¿Tienda nueva? Agrégala en Catálogo → Tiendas." No uses `StorePickerField`.
     - "Tamaño del paquete": cantidad + unidad compatible, con primero las mismas abreviaturas que `primaryUnits`. Sin paquete grande en esta hoja.

     Eso arma un `NewBrandDraft`.
   - **"Paquetes":** `Stepper` (1 a 99). Empieza en `suggested.packages`, o en 1.
   - **"Precio de un paquete":** campo de dinero. Empieza con el precio más reciente de esa marca, si tiene, y se lee con `RecordPriceModel.parsePriceCents`. Si es distinto del anterior, muestra debajo "Antes: $28.00 (+$4.00)".
   - En grande: "Total: $64.00".
   - "Al carrito" guarda el `ShoppingPurchaseDraft` en `purchases[ingredientId]`, con `Haptics.success()`, y cierra. **No** escribe en `LocalStore`: nada se guarda en tus datos hasta "Guardar compra".

6. **`ShoppingSummarySheet`** ("Resumen de la compra"):
   - Una sección por tienda (la tienda de la marca elegida o la de la marca nueva; sin tienda: "Sin tienda") con sus compras y el total de la tienda.
   - Total general y `DatePicker` "¿Cuándo compraste?" (por defecto ahora).
   - Texto en gris: "Al guardar: se suma a tu inventario, se guardan los precios nuevos y se registra un gasto por tienda en Finanzas."
   - Botón primario "Guardar compra":
     - `let previous = store.data`. Luego, en un solo `store.mutate`, `completeShoppingTrip(purchases: Array(purchases.values), spentAt:)`.
     - Si sale bien: `DraftStore.shared.discard(.new(.shopping))`, `Haptics.success()` y navega a `ShoppingResultView`, pasándole el `ShoppingTripResult` y `store.data.recipeCostChanges(comparedTo: previous, now:)`.
     - Si falla: `Haptics.error()` y el `detail` del `DomainError` en la hoja, sin perder el carrito.

7. **`ShoppingResultView`** ("Compra guardada", sin botón para volver atrás; solo "Listo", que cierra toda la hoja del flujo):
   - Un ícono `checkmark.seal` y "Guardamos N compras, M gastos en Finanzas y K precios nuevos".
   - Si hay marcas nuevas, "Marcas nuevas: …".
   - Si hay cambios de costo, la sección "Tus recetas cambiaron de costo": "Pastel de chocolate: $210.00 → $225.00 (+$15.00)" con flecha hacia arriba o abajo. La sube en tono de advertencia; la baja en éxito.
   - Sin cambios: "Tus costos siguen igual."

8. **Accesibilidad y movimiento:** palomear anima con `Motion.animation(Motion.content, reduceMotion:)` y `Haptics.selection()`. Cada fila tiene un `accessibilityLabel` completo ("Harina, te faltan 1,200 gramos, sugerido 2 paquetes Selecta por 60 pesos, sin palomear") y la acción de palomear como `accessibilityAction`. Todo se lee con letra AX3.

9. **Previews:** no puedes tocar `PreviewData.swift`. En los previews arma los datos con las reglas de KitchenKit sobre `PreviewData` (crear un pedido con `createOrder`, una compra con `recordPurchase`) y usa `LocalStore.preview(data)`. Cada vista nueva lleva previews claro y AX3. `ShoppingResultView` lleva un preview con cambios de costo armados a mano.

**Criterios de aceptación.**
1. `git status` solo muestra los archivos del alcance. En `DraftStore.swift`, el diff es una sola línea.
2. La única escritura en los datos es `completeShoppingTrip` dentro de `store.mutate`. Palomear, editar y quitar solo tocan el modelo y el borrador.
3. Ambos extremos de cada cable existen: el botón de Pedidos abre `ShoppingSetupView`; Setup navega a la lista; la fila abre `PurchaseEntrySheet`; "Terminar compra" abre el resumen; "Guardar compra" llama a la regla y navega al resultado; "Listo" cierra todo. El borrador se guarda, se restaura y se descarta en los momentos del requisito 2.
4. Ningún cálculo de faltantes, paquetes, precios o costos se hace en la pantalla: todo sale de `shoppingList`, `priceComparison` y `recipeCostChanges`. Solo se permiten la multiplicación paquetes × precio para mostrar el total de la hoja y la diferencia contra el precio anterior.

Si algo choca con el alcance o con el contrato (un tipo, una firma, la tienda nueva del requisito 5), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en `Catalog/`, `Home/` y `Orders/OrderDetail*`).

### FIN DEL PROMPT PARA GEMINI
