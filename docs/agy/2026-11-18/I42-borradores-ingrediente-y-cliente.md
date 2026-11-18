Bloque I42. Rama `main`. Corre en paralelo con I41 e I44 (alcances distintos). I43 (receta) espera a que se audite I41. Claude dejó `DraftStore`, `DraftRestoredBanner` y las reglas en `docs/agy/_borradores.md`. Verificado: `CatalogView` abre `IngredientFormView(mode: .create)`, `IngredientDetailView` lo abre en `.edit`, y `RecipeItemPicker` lo abre con `initialName` y `onSave` (formulario dentro de otro: sin borrador). `CustomersView` abre `CustomerFormView(store:)`, `CustomerDetailView` con `customer:` (editar), y `CustomerPickerSheet` con `initialName` y `onSave` (sin borrador).

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I42 de AyeKitchen: borradores en el formulario de ingrediente y en el de cliente (iOS).** Trabaja en la rama `main`. Sigue `GEMINI.md` (sobre todo "Integridad de los datos" y la regla de iOS de no compilar), `DESIGN.md`, `docs/agy/_pantallas-locales.md` y, completo, `docs/agy/_borradores.md` (las reglas de este bloque). Antes de escribir, lee completos `ios/aye-kitchen/aye-kitchen/Core/Local/DraftStore.swift`, `ios/aye-kitchen/aye-kitchen/Design/DraftRestoredBanner.swift`, `Features/Catalog/IngredientFormView.swift` y `Features/Customers/CustomerFormView.swift`.

**Alcance cerrado** (dentro de `ios/aye-kitchen/aye-kitchen/Features/`): `Catalog/IngredientFormView.swift`, `Customers/CustomerFormView.swift`, y en `Recipes/RecipeItemPicker.swift` y `Orders/CustomerPickerSheet.swift` solo agregar `usesDraft: false` a la llamada que abre el formulario. Nada más.

**Lo que ya existe y no cambia:** cómo se guarda cada formulario, sus validaciones y mensajes; en ingrediente, el llenado automático por nombre, "Autorrellenado", la sección "Primera marca" con `PackageSizeField` y el flujo de `hasSavedIngredientWithoutPrice`.

**Requisitos.**
1. **Ingrediente.** `IngredientFormDraft` con: nombre, cómo se mide, grupo, notas, equivalencias (por fila: `unitId` y el texto escrito; y si la fila estaba autorrellenada, el texto con que se puso, para que al restaurar siga diciendo "Autorrellenado"), y en "nuevo" también la primera marca: marca, tienda elegida (lo que haya en `selectedSupplier`, guardado de forma que se pueda reconstruir; si la tienda ya no existe, queda sin tienda), tamaño del paquete (el texto de cantidad, la unidad elegida por id, y si está en mayoreo: piezas, texto por pieza y unidad por pieza; lee `PackageSizeInput` para saber qué necesitas y restaura con lo que ya expone; si no alcanza sin cambiar `PackageSizeField.swift`, detente y pregunta) y el precio como texto. Al restaurar, que el llenado automático no pise lo restaurado: lo restaurado cuenta como escrito por la persona (marca el selector de medida como tocado si el borrador lo trae distinto al de por defecto).
2. Llave: "nuevo" `DraftStore.Key.new(.ingredient)`; "editar" `.edit(.ingredient, id:)` con el `updatedAt` del ingrediente.
3. Después de un guardado exitoso (incluido el caso de guardar sin precio que se queda abierto con "Listo"), el borrador se borra y ya no se vuelve a guardar al cerrar.
4. **Cliente.** `CustomerFormDraft` con nombre, teléfono y notas. Llaves `Key.new(.customer)` y `.edit(.customer, id:)` con el `updatedAt` del cliente. Como hoy los campos son `@State` de la vista, puedes llevar la lógica de borrador en la vista o en un pequeño modelo `@Observable` en el mismo archivo; tú decides, pero sin cambiar lo que hace Guardar.
5. Todo lo demás según `docs/agy/_borradores.md` (Cancelar con diálogo, deslizar, segundo plano, aviso con Descartar, previews).

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra los cuatro archivos del alcance.
2. Catálogo → Nuevo ingrediente → escribir "Harina", marca y precio → deslizar hacia abajo → volver a "Nuevo ingrediente": todo está como lo dejaste, con el aviso. "Descartar" lo deja vacío.
3. Editar un ingrediente, cambiar notas, Cancelar → "Guardar borrador" → abrirlo de nuevo: las notas cambiadas con el aviso; el ingrediente guardado no cambió. Si mientras tanto se guarda ese ingrediente por otro camino, el borrador ya no aparece.
4. Desde el buscador de una receta o de un pedido, crear ingrediente o cliente no guarda ni muestra borradores.
5. Ningún dato cambia sin tocar Guardar.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en recetas y pedidos).

### FIN DEL PROMPT PARA GEMINI
