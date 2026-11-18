Bloque I44. Rama `main`. Corre en paralelo con I41 e I42 (alcances distintos). Claude dejó `DraftStore`, `DraftRestoredBanner` y las reglas en `docs/agy/_borradores.md`. Verificado: `HomeView` y `OrdersView` abren `OrderFormView(.create, store:)`; `OrderDetailView` lo abre con `mode: .edit(orderId:)`. El modelo es `OrderFormModel` (`Features/Orders/OrderFormModel.swift`) con `customerId`, `customerName`, `customerPhone`, `deliveryAt`, `notes` e `items: [DraftOrderItem]` (ojo: `DraftOrderItem` es el nombre que ya tienen las líneas del formulario; no tiene que ver con estos borradores y no se renombra).

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I44 de AyeKitchen: borradores en el formulario de pedido (iOS).** Trabaja en la rama `main`. Sigue `GEMINI.md` (sobre todo "Integridad de los datos" y la regla de iOS de no compilar), `DESIGN.md`, `docs/agy/_pantallas-locales.md` y, completo, `docs/agy/_borradores.md` (las reglas de este bloque). Antes de escribir, lee completos `ios/aye-kitchen/aye-kitchen/Core/Local/DraftStore.swift`, `ios/aye-kitchen/aye-kitchen/Design/DraftRestoredBanner.swift`, `Features/Orders/OrderFormView.swift` y `Features/Orders/OrderFormModel.swift`.

**Alcance cerrado:** `ios/aye-kitchen/aye-kitchen/Features/Orders/OrderFormView.swift` y `OrderFormModel.swift`. Nada más. (`CustomerPickerSheet.swift` lo toca I42; no lo toques.)

**Lo que ya existe y no cambia:** cómo se guarda el pedido, los precios sugeridos, las validaciones, `DraftOrderItem` y su nombre.

**Requisitos.**
1. `OrderFormDraft` con: `customerId` (o nulo) más nombre y teléfono escritos, fecha y hora de entrega, notas, y por línea: `recipeId`, cómo se vende (`soldBy`), el texto de cantidad, el texto de precio y si tenía precio propio. Al restaurar, reconstruye cada línea como lo hace hoy el formulario al agregar una receta (lee cómo se arma un `DraftOrderItem` y reutiliza esa función o camino; no copies la lógica de precios), y después pon los textos del borrador. Una línea cuya receta ya no existe o está borrada se omite; si se omitió alguna, el aviso de borrador recuperado lleva debajo, en `.footnote` y `.inkMuted`, "Quitamos una receta que ya no existe." (o "N recetas"). Si el cliente ya no existe, queda sin cliente pero con el nombre y teléfono escritos.
2. Llaves: "nuevo" `DraftStore.Key.new(.order)`; "editar" `.edit(.order, id:)` con el `updatedAt` del pedido. Un pedido que se edita y recibe un pago (eso cambia su `updatedAt`) pierde el borrador: está bien así.
3. Hay cambios si cualquiera de esos campos es distinto de como abrió el formulario (en "nuevo", la fecha de entrega por defecto no cuenta como cambio por sí sola).
4. Todo lo demás según `docs/agy/_borradores.md` (Cancelar con diálogo, deslizar, segundo plano, aviso con Descartar, borrar al guardar, previews). El aviso va arriba de todo, dentro del `ScrollView`.

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra los dos archivos del alcance.
2. Inicio → Nuevo pedido → elegir cliente, agregar 2 recetas con cantidades y precios → deslizar hacia abajo → Pedidos → Nuevo: todo igual, con el aviso; los totales coinciden con los de antes.
3. "Descartar" deja el pedido nuevo vacío; Guardar crea el pedido y el siguiente "Nuevo pedido" abre vacío sin aviso.
4. Ningún pedido se crea ni cambia sin tocar Guardar.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en recetas, ingredientes y clientes).

### FIN DEL PROMPT PARA GEMINI
