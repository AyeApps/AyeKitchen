# I65 — Contar: aviso de lo destinado a pedidos en proceso

Bloque I65, rama main. Un solo bloque, sin paralelos. Lo ejecuta un subagente Sonnet. Pedido del usuario (2026-12-08): al contar el inventario, un aviso de los pedidos en proceso que le recuerde que una parte del ingrediente ya está destinada a un pedido y no debe entrar como extra. Solo interfaz: no cambia datos ni reglas.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: en la hoja "Contar lo que tienes" (modo conteo), mostrar un aviso con los pedidos en proceso que usan ese ingrediente: cuánto es para cada uno, si ya se descontó del inventario o todavía no, y una indicación clara de qué hacer al contar. Caso que se quiere evitar: la persona separó 250 g de harina para un pedido en proceso que ya se descontó de la app; si cuenta esos 250 g como parte de lo que tiene, la app los verá como un extra.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementModel.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementSheet.swift
Nada más. No toques KitchenKit.

Puntos de integración ya verificados:
- En KitchenKit existen y son públicas: store.data.orders (cada Order con id, customerName, deliveryAt, status y items; OrderStatus tiene pendiente, enProceso, entregado y cancelado); hasConsumedStock(orderId:) (verdadero si el pedido ya tiene descuentos activos de inventario); orderStockPlan(orderId:), que devuelve líneas StockPlanLine con ingredientId, recipeId, recipeName, presentationId (marca) y quantity (texto en unidad base) de lo que se descontaría de ese pedido (solo ingredientes con inventario); y stockMovements, donde los descuentos de pedido son movimientos con kind orderUse, orderId, ingredientId, quantity negativa, presentationId (marca o nulo) y uses. Lee las firmas reales en ios/KitchenKit/Sources/KitchenDomain/Rules/InventoryQueries.swift y Entities.swift.
- StockMovementModel ya tiene mode, ingredientId, ingredient (con baseUnit), store y la sección de orígenes de la diferencia de I58 (countDifference, sourceLines). StockMovementSheet.countFields dibuja la ayuda, las filas del conteo guiado, el total y la sección de I58. Los nombres de marca salen de store.data.presentations (brand); una marca borrada se muestra como "Marca borrada".
- Un pedido ya descontado: sus cantidades salen de sus movimientos orderUse activos de ese ingrediente (suma de quantity en valor absoluto, y las marcas de sus movimientos). Un pedido en proceso aún no descontado: sus cantidades salen de las líneas de orderStockPlan de ese pedido para ese ingrediente.

Requisitos:
1. Modelo: una propiedad calculada, solo para el modo conteo, que arma la lista de pedidos en proceso (status enProceso, activos) que usan este ingrediente, ordenados por fecha de entrega (el más próximo primero). Para cada uno: id, nombre del cliente, fecha de entrega, cantidad en unidad base para este ingrediente, si ya se descontó (hasConsumedStock) y los nombres de las marcas involucradas (de los movimientos o del plan; nulo equivale a "a granel o sin marca"). Los pedidos que no usan el ingrediente no aparecen. Calcula además dos totales: lo ya descontado y lo aún no descontado, ambos en unidad base. Si la lista está vacía, no hay aviso.
2. Pantalla: en countFields, justo debajo de la línea de ayuda del conteo y antes de las filas, una tarjeta de aviso (fondo accentSoft, borde fino del diseño, radio de tarjeta, sin sombra) con un icono de información, el título "Pedidos en proceso usan este ingrediente" y, debajo, hasta 3 pedidos con el formato "Pedido de <cliente> · entrega <fecha corta> · <cantidad con unidad base> · ya descontado" o "· aún no descontado" (más la marca si hay una sola: "· Lala entera"); si hay más de 3, una línea "y N más". Texto de cada pedido en inkPrimary, y el texto sobre accentSoft donde sea énfasis en accentTextDeep, nunca accentInk.
3. Debajo de la lista, una o dos frases según haya cantidades: si hay lo ya descontado: "Ya descontamos <X> de tu inventario para esos pedidos. Si siguen separados en tu cocina, no los cuentes: se verían como extra." Si hay lo aún no descontado: "<Y> son para pedidos que todavía no descuentas. Cuéntalos normal; se descuentan cuando descuentes el pedido." Con la unidad base y el formato de cantidades de la hoja.
4. En la sección "¿De dónde sale la diferencia?" de I58, cuando la diferencia es positiva y lo ya descontado es mayor que cero, agrega una línea de ayuda extra al final: "Si el extra es producto separado para un pedido en proceso, quítalo del conteo en vez de explicarlo aquí." No cambies su lógica ni sus reglas.
5. El aviso es solo informativo: no bloquea guardar, no cambia el total ni la diferencia, no modifica pedidos ni inventario y no escribe nada.
6. Accesibilidad y estilo: estilos kitchen existentes, textos en español de México, VoiceOver con una etiqueta que lea el título y cada pedido completo, Dynamic Type grande sin recortes (la tarjeta crece), reduceMotion respetado. Sin colores nuevos.
7. Vistas previas (DEBUG): agrega una vista previa de la hoja de conteo con un pedido en proceso ya descontado y otro sin descontar (arma los datos con las reglas existentes sobre los datos de ejemplo: crea o usa pedidos de ejemplo, cambia su estado con updateOrder y descuenta uno con consumeOrderStock), y no dejes de compilar las demás.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, respaldos congelados, todo KitchenKit, las hojas de compra y ajustes, las pantallas de pedidos y el resto de la app.

Ejemplo que debe funcionar: harina con un pedido de Ana en proceso, ya descontado, con 250 g; abres Contar y ves la tarjeta "Pedidos en proceso usan este ingrediente" con "Pedido de Ana · entrega 12 dic · 250 g · ya descontado" y el texto "Ya descontamos 250 g de tu inventario para esos pedidos. Si siguen separados en tu cocina, no los cuentes: se verían como extra." Un ingrediente sin pedidos en proceso no muestra la tarjeta.

Criterios de aceptación: el ejemplo funciona; pedidos pendientes, entregados o cancelados no aparecen; un pedido en proceso sin descontar muestra "aún no descontado" y el texto de "cuéntalos normal"; guardar el conteo sigue funcionando igual. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
