Bloque I46. Rama `main`. Espera a que Claude audite K10. Corre en paralelo con I47 e I48 (alcances separados). Pantallas de inventario dentro del Catálogo: lo que tienes, mínimo, merma, compras, salidas, conteos, historial y "¿Dónde sale más barato?". Claude no dejó esqueleto: todo lo de KitchenKit ya existe (K10) con los nombres de `docs/agy/_inventario.md`.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I46 de AyeKitchen: inventario en el Catálogo (iOS).** Trabaja en la rama `main`.

**Antes de escribir, lee completos:**
- `GEMINI.md`: "Integridad de los datos" y "Reglas de iOS". No compilas la app ni abres el simulador; revisa tu código a mano. Claude compila al auditar.
- `docs/agy/_pantallas-locales.md`: reglas de datos, errores y previews.
- `docs/agy/_inventario.md`: qué significa cada cosa y la API exacta que vas a llamar. **Lee también las firmas reales** en `ios/KitchenKit/Sources/KitchenDomain/Rules/InventoryRules.swift`, `InventoryQueries.swift` y `ShoppingRules.swift` (`priceComparison`). Si una firma no coincide con el contrato, detente y pregunta.
- En `ios/aye-kitchen/aye-kitchen/`: `Features/Catalog/IngredientDetailView.swift`, `Features/Catalog/CatalogView.swift` (su toolbar), `Features/Catalog/BrandDetailView.swift` y `Features/Catalog/RecordPriceModel.swift` (patrón de hoja con Model, `parsePriceCents` y manejo de errores), `Features/Recipes/RecipeLineModel.swift` (`availableUnits` y `primaryUnits`: así se eligen unidades compatibles), `Features/Recipes/RecipeDetailView.swift` (cómo se pinta cada línea de costo) y en `Design/` `Chip.swift` (`ChipTone.warning`), `Buttons.swift`, `Containers.swift` (`RowGroup`), `Motion.swift` (`Motion`, `Haptics`) y `KeyboardDismiss.swift`. En `Core/Format/`: `Quantity.format`, `Quantity.parse`, `Money.format`, `Money.formatPerUnit(costPerBaseUnit:baseUnit:)` (recibe centavos por unidad base, que es justo `StorePrice.pricePerBaseUnit`).

**Alcance cerrado. Solo estos archivos de `ios/aye-kitchen/aye-kitchen/Features/`:**
- Nuevos: `Catalog/InventoryView.swift`, `Catalog/InventoryModel.swift`, `Catalog/IngredientInventorySection.swift`, `Catalog/StockMovementSheet.swift`, `Catalog/StockMovementModel.swift`, `Catalog/InventorySettingsSheet.swift`, `Catalog/StockHistoryView.swift`, `Catalog/PriceComparisonSection.swift`.
- Modificados: `Catalog/IngredientDetailView.swift` (solo agregar las dos secciones), `Catalog/CatalogView.swift` (solo el botón del toolbar) y `Recipes/RecipeDetailView.swift` (solo la nota de merma en la línea, requisito 7).
- No toques `Core/`, `App/`, `Design/`, `ios/KitchenKit/`, `PreviewData.swift`, `project.pbxproj`, ni las carpetas `Orders/`, `Home/` y `Shopping/` (otros bloques trabajan ahí).

**Lo que ya existe y no cambia:** las secciones actuales de `IngredientDetailView` y su orden (Marcas y precios, Cómo lo mides, Equivalencias, Notas, Fotos), el botón Editar, `IngredientFormView` (la merma y el mínimo **no** van en el formulario del ingrediente), los botones del toolbar del Catálogo que ya existen, y todo cálculo de costos.

**Requisitos.**

1. **Cómo se muestran las cantidades.** Siempre con `Quantity.format(texto)` seguido de la unidad base (`ingredient.baseUnit.rawValue`), como ya lo hace `IngredientDetailView` en Equivalencias. Un inventario negativo se muestra como "0 g" con una nota en gris: "Registraste más salidas que compras. Cuenta lo que tienes para cuadrarlo." Lo que la persona escribe se lee con `Quantity.parse` (acepta coma o punto). Para el conteo, que puede ser 0, acepta también "0".

2. **Selector de unidad** (en las hojas de cantidad): `LocalStore.data.availableUnits(now:)` filtrado a la `baseUnit` del ingrediente, más las unidades que tengan equivalencia en `ingredient.conversions`. Las primeras opciones son las mismas abreviaturas que `primaryUnits` de `RecipeLineModel` (g, kg, tz, cda, cdta / ml, l, … / pz, doc); las demás van en un submenú "Más unidades". Por defecto, la unidad base. Se manda `unitId` (el id de la unidad base del sistema también vale, o nulo para la base).

3. **`IngredientInventorySection`** (vista con `ingredientId` y `store`, con su propio `@State` para las hojas). Va en `IngredientDetailView` como una `Section` nueva "Inventario" **justo después** de "Marcas y precios":
   - Arriba, en grande: "Tienes 1,500 g". Debajo, en gris: "Último conteo: hace 3 días" (de `lastCountAt` de `inventoryList`, con `RelativeDateTimeFormatter` en español) o "Aún no lo has contado".
   - Si `isTracked` es falso: el texto "Aún no llevas inventario de este ingrediente." y un botón primario "Contar lo que tengo" que abre la hoja de conteo.
   - Si tiene mínimo: fila "Mínimo: 2,000 g". Si está bajo el mínimo, un `Chip` "Bajo el mínimo" con tono `.warning`.
   - Si tiene merma: fila "Merma al preparar: 15%".
   - Botón "Ajustar mínimo y merma" que abre `InventorySettingsSheet`.
   - Tres acciones en una fila (o una debajo de otra en letra de accesibilidad): "Compré", "Salió" y "Contar". Cada una abre `StockMovementSheet` en su modo.
   - Los últimos 3 movimientos de `stockHistory(ingredientId:)` (fila del requisito 6) y un `NavigationLink` "Ver todo" a `StockHistoryView` si hay más de 3.
   - Pie de sección: "Lo que tienes se calcula con tus compras, salidas, pedidos y conteos."

4. **`StockMovementSheet` + `StockMovementModel`** (hoja con `NavigationStack`, Cancelar / Guardar, `.keyboardDismissable()`, `Haptics.success()` al guardar, `Haptics.error()` y el mensaje si falla). Se inicializa con `ingredientId`, `mode` y `store`. `mode` es un enum del Model: `.purchase`, `.out` y `.count`. Título: "Registrar compra", "Registrar salida" o "Contar lo que tienes".
   - **Compra:**
     - Picker "Marca" con las marcas activas del ingrediente (`data.presentations(...)` o la consulta del catálogo que ya usa `IngredientBrandsSection`; texto "Selecta · Walmart · 1,000 g") más la opción "Sin marca".
     - Con marca: un `Stepper` "Paquetes: 2" (1 a 99) y, en gris, "= 2,000 g".
     - Sin marca: campo de cantidad + selector de unidad.
     - Campo opcional "¿Cuánto pagaste en total?" (`RecordPriceModel.parsePriceCents`). Nota opcional.
     - Guarda con `recordPurchase`. **No** registra precio ni gasto (eso es del modo compras; dilo en el pie: "Para guardar el precio y el gasto usa la lista de compras en Pedidos.").
   - **Salida:**
     - Picker segmentado con "Lo usé para otra cosa" (`.externalUse`) y "Se echó a perder" (`.waste`).
     - Cantidad + unidad, nota opcional ("¿Para qué?").
     - Guarda con `recordStockOut`.
   - **Contar:**
     - Campo "¿Cuánto tienes ahora?" + unidad.
     - Debajo, en gris: "La app cree que tienes 1,500 g. Guardamos la diferencia."
     - Guarda con `recordCount`.
   - El botón Guardar se deshabilita hasta que la cantidad es válida. Fecha: un `DatePicker` compacto "Cuándo" (por defecto ahora) que se manda como `occurredAt`.

5. **`InventorySettingsSheet`** (Cancelar / Guardar). Llama a `setInventorySettings`.
   - **"Avísame si tengo menos de"**: cantidad + unidad (requisito 2). Vacío = sin mínimo.
   - **"Merma al preparar"**: campo entero con "%", de 0 a 90. Vacío o 0 = sin merma. Debajo, una ayuda en gris: "Lo que se pierde al limpiarlo o prepararlo (cáscara, hueso, lo que se queda en el molde). Sube el costo de tus recetas y lo que te pide comprar." Si escribe 15, muestra un ejemplo en vivo: "Para usar 1,000 g compras 1,176 g." Calcula ese ejemplo en el Model solo para mostrarlo, con 100 ÷ (100 − w) en `Decimal`; no se guarda.
   - Arranca con los valores actuales del ingrediente. Errores con el `detail` del `DomainError`.

6. **`StockHistoryView`**: lista de `stockHistory(ingredientId:)`.
   - Cada fila: ícono por tipo (`cart` compra, `list.clipboard` pedido, `arrow.up.right` consumo de fuera, `trash` merma, `checklist` conteo, `questionmark` desconocido) y texto ("Compra · 2 × Selecta", "Pedido de Ana", "Lo usé para otra cosa", "Se echó a perder", "Conteo: 2,000 g").
   - A la derecha, el cambio con signo ("+2,000 g", "−250 g"; en el conteo, la diferencia). Debajo, la fecha y la nota.
   - El nombre del cliente sale de `orderId` con `data.orders` (aunque el pedido esté borrado).
   - Deslizar para borrar abre un `confirmationDialog` "¿Borrar este movimiento?" con el mensaje "Lo que tienes se recalcula sin él." y llama a `deleteStockMovement`. Los `orderUse` **no** se pueden borrar aquí (sin acción de deslizar): se regresan desde el pedido.

7. **Merma en el detalle de la receta** (`RecipeDetailView`, solo la fila de cada línea de ingrediente): si el ingrediente de la línea tiene `wastePercent`, agrega debajo del costo, en gris y en letra pequeña, "incluye 15% de merma". Búscalo por `refId` en `store.data.ingredients`. No cambies nada más del archivo.

8. **`PriceComparisonSection`** (vista con `ingredientId` y `store`). Va en `IngredientDetailView` como `Section("¿Dónde sale más barato?")` justo después de "Inventario", **solo** si `priceComparison(ingredientId:now:)` tiene 2 o más marcas.
   - Cada fila: "Marca · Tienda" (o "Marca" si no hay tienda), el precio comparable con `Money.formatPerUnit(costPerBaseUnit: pricePerBaseUnit, baseUnit:)` ("$28 el kg") y, en gris, "Paquete de 1,000 g a $28.00".
   - La primera lleva un `Chip` "Más barato" (tono `.success`).
   - Las que tienen `isStale` llevan `Chip` "Precio viejo" (`.warning`) y, en gris, "hace N días".
   - Pie: "Comparamos solo los precios que registraste."

9. **`InventoryView` + `InventoryModel`**: pantalla "Inventario" con `inventoryList(now:)`, calculada una vez por `store.revision` (regla 2 de `_pantallas-locales.md`).
   - Secciones "Bajo el mínimo", "Con inventario" y "Sin inventario" (esta última con pie "Cuenta lo que tienes para empezar a llevarlo.").
   - Fila: nombre, lo que tienes y, si está bajo el mínimo, el `Chip`. Tocar una fila navega a `IngredientDetailView(ingredientId:store:)`.
   - Barra de búsqueda por nombre (`.searchable`).
   - Si no hay ingredientes, `ContentUnavailableView` "Aún no tienes ingredientes".
   - **Entrada:** en `CatalogView`, dentro del `ToolbarItemGroup(placement: .topBarTrailing)` que ya existe, un botón con `Image(systemName: "shippingbox")` y `accessibilityLabel("Inventario")`, **antes** del de filtros. Abre `InventoryView` con `.sheet` y su propio `NavigationStack`, con botón "Listo" para cerrar.

10. **Animaciones y accesibilidad:** cambios de contenido con `Motion.animation(Motion.content, reduceMotion:)`. Cada fila con un `accessibilityLabel` que se entienda solo ("Harina, tienes 1,500 gramos, bajo el mínimo"). Todo debe leerse con letra de accesibilidad 3 (las filas pasan a vertical).

11. **Previews:** `LocalStore.preview()` no tiene movimientos y no puedes tocar `PreviewData.swift`. En los previews de tus archivos arma los datos con las reglas de K10 sobre `PreviewData` (por ejemplo `var data = ...; try? data.recordPurchase(...)`) y pásalos con `LocalStore.preview(data)`. Cada vista nueva lleva previews claro y con letra AX3.

**Criterios de aceptación.**
1. `git status` solo muestra los archivos del alcance.
2. Todas las escrituras pasan por `store.mutate` con las reglas de K10. Ninguna pantalla calcula inventario, merma ni precios por su cuenta (salvo el ejemplo del requisito 5, que no se guarda).
3. Ambos extremos de cada cable existen: el botón del Catálogo abre `InventoryView`; cada acción abre su hoja; cada hoja llama a su regla; el historial borra con `deleteStockMovement`.
4. Ninguna sección existente del detalle del ingrediente cambió de texto ni de orden.

Si algo choca con el alcance o con el contrato (un tipo, una firma), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en `Orders/`, `Home/` y `Shopping/`).

### FIN DEL PROMPT PARA GEMINI
