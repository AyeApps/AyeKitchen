# Reglas de borradores en formularios (I42–I44)

Pedido del usuario (2026-11-18): "guardar drafts: si me salgo de un ingrediente o receta sin guardar, igual para pedido y cliente, que se llenen los campos y no se guarde hasta que le des al botón".

Claude ya dejó (no se modifican; si falta algo, detente y pregunta):
- `ios/aye-kitchen/aye-kitchen/Core/Local/DraftStore.swift`: `DraftStore.shared` con `load(_:as:currentUpdatedAt:)`, `save(_:for:baseUpdatedAt:)`, `discard(_:)`, `hasDraft(_:)`; llaves `DraftStore.Key.new(.ingredient)` y `.edit(.ingredient, id:)` (tipos `.ingredient`, `.recipe`, `.order`, `.customer`). Lee su comentario completo antes de usarlo.
- `ios/aye-kitchen/aye-kitchen/Design/DraftRestoredBanner.swift`: `DraftRestoredBanner(savedAt:onDiscard:)`.

Reglas (valen para cada formulario):
1. **Integridad de los datos.** Un borrador nunca se escribe en `LocalStore` ni pasa por las reglas de KitchenKit. Lo único que cambia los datos sigue siendo el botón Guardar con la regla de siempre. No toques `Entities.swift`, `KitchenData.swift` ni el respaldo.
2. **Qué se guarda.** En el archivo del modelo del formulario, un `struct <Formulario>Draft: Codable, Equatable` con los campos que la persona puede escribir o elegir, como están en el formulario (textos tal cual, sin convertir: así se restaura exactamente lo que había). Ids de cosas elegidas (cliente, receta, unidad, tienda) se guardan como id; al restaurar, si ese id ya no existe o está borrado, ese campo queda como si no se hubiera elegido.
3. **Cuándo se guarda.** Solo si hay cambios respecto a como abrió el formulario (vacío en "nuevo"; lo guardado en "editar"). Momentos: al elegir "Guardar borrador" en Cancelar; cuando la hoja se cierra deslizando hacia abajo (`onDisappear` sin haber guardado ni descartado); y cuando la app pasa a segundo plano con el formulario abierto (`scenePhase` = `.background`). No se guarda en cada letra.
4. **Cancelar con cambios.** "Cancelar" con cambios abre un `confirmationDialog` "¿Qué hacemos con lo que escribiste?" con: "Guardar borrador" (guarda y cierra), "Descartar cambios" (rol destructivo: borra el borrador y cierra) y "Seguir editando" (rol cancelar). Sin cambios, Cancelar cierra y borra cualquier borrador de esa llave.
5. **Al abrir.** "Nuevo": si hay borrador de `Key.new(tipo)`, llena los campos con él y muestra `DraftRestoredBanner` como primera fila. "Editar": `load` con `currentUpdatedAt` = `updatedAt` del registro (si cambió desde el borrador, `load` ya lo descarta y devuelve nulo). En "editar", `save` lleva `baseUpdatedAt` = `updatedAt` del registro al abrir.
6. **Descartar en el aviso.** Borra el borrador y vuelve los campos a como abre el formulario sin borrador (vacío o lo guardado), con `Motion.content`. El aviso desaparece.
7. **Guardar con éxito.** Borra el borrador de esa llave (en "nuevo", `Key.new`; en "editar", la del registro).
8. **Formularios abiertos desde otro formulario** (crear ingrediente desde el buscador de una receta, crear cliente desde el buscador de un pedido) no usan borradores: ni leen ni guardan. Por eso cada formulario recibe `usesDraft: Bool` en su `init` (por defecto `true`) y esos dos llamadores pasan `false`.
9. **Previews:** con `.preview()` no hay cuenta abierta y `DraftStore` no hace nada; no hace falta tratarlo aparte. Agrega un preview del formulario mostrando el aviso (puedes forzarlo con un estado inicial del modelo solo para el preview).
10. **Pruebas:** no hay pruebas de UI; revisa a mano los cuatro momentos (Cancelar → Guardar borrador, deslizar, segundo plano, Guardar con éxito) leyendo tu código.
