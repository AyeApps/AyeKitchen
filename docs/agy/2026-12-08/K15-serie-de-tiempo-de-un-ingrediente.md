# K15 — Datos: serie de tiempo de un ingrediente (uso y nivel por fuente, por día, semana o mes)

Bloque K15, rama main, lógica compartida (KitchenKit). Solo consultas nuevas: no agrega campos al formato, no sube schema_version y no necesita respaldo congelado nuevo. I64 (la gráfica en pantalla) espera a que K15 esté auditado. Lo ejecuta un subagente Sonnet. Pedido del usuario (2026-12-08): una gráfica de columnas y línea donde las líneas sean los niveles de cada marca del ingrediente y las columnas sean el uso del ingrediente, todo por día, semana o mes según elija la persona.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: dos funciones de consulta en KitchenKit. Una: el inventario por fuente "a una fecha" (el nivel que había de cada marca y de a granel al final de un momento dado). Otra: una serie de tiempo de un ingrediente con, por cada periodo (día, semana o mes), cuánto se usó en pedidos de cada fuente y cuál era el nivel de cada fuente al cierre del periodo.

IMPORTANTE, integridad de datos: ya hay personas usando la app con datos reales. Lee primero la sección "Integridad de los datos" de /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/GEMINI.md y obedécela por encima de este spec. Este bloque solo agrega consultas: no toca Entities.swift ni el formato ni los respaldos congelados, no edita ninguna prueba existente y no escribe nada en los datos.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/KitchenKit/Sources/KitchenDomain/Rules/InventoryQueries.swift (solo AGREGAR tipos y funciones, y el parámetro opcional nuevo de stockBySource)
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/KitchenKit/Tests/KitchenDomainTests/InventoryRulesTests.swift (solo agregar una suite nueva al final)
Nada más. No toques la app iOS.

Puntos de integración ya verificados:
- stockBySource(ingredientId:) (K14, InventoryQueries.swift, alrededor de la línea 602) recorre los movimientos activos del ingrediente en orden cronológico (occurredAt, luego createdAt, luego id) manteniendo un saldo por fuente y devuelve filas SourceStock con presentationId (nulo = a granel o sin marca), expected (Decimal en unidad base) e isApproximate; la suma de las filas es exactamente stockOnHand. Todo su criterio (compras, descuentos de pedido, ajustes, conteos con counts, conteos con orígenes, primero entra primero sale, normalización de negativos) ya está probado y no debe cambiar.
- usageHistory(ingredientId:) (K14) agrupa los descuentos de pedido (kind orderUse, activos) por receta y marca. Un descuento de pedido trae presentationId (su fuente) y, desde K13, uses; los anteriores a K13 no traen ni uses ni marca.
- La zona horaria del negocio está en settings.timezone (por ejemplo "America/Mexico_City"); SummaryQueries.swift ya construye un TimeZone con un respaldo a Mexico City o a GMT. Reutiliza esa misma forma de resolver la zona, no inventes otra.
- Qty.decimal y Qty.text convierten entre texto y Decimal; los movimientos traen occurredAt.

Requisitos:
1. stockBySource gana el parámetro opcional asOf (una fecha, nulo por defecto). Con asOf, solo se consideran los movimientos activos con occurredAt menor o igual a esa fecha. Sin el parámetro, el resultado debe ser idéntico al de hoy (todas las pruebas existentes de stockBySource siguen pasando sin editarse).
2. Tipos nuevos públicos: una granularidad (día, semana, mes); un punto de la serie con el inicio y el fin del periodo, el uso por fuente (lista de pares fuente y cantidad positiva en unidad base; fuente nula = a granel o sin marca) y el nivel por fuente (lista de pares fuente, nivel en unidad base y si es aproximado); y un resultado de la serie con la lista de puntos y la lista de fuentes que aparecen en ella, en un orden estable (las marcas por la fecha de su primera compra, y la fuente nula al final).
3. Función nueva, por ejemplo stockTimeline(ingredientId:granularity:periods:now:), que devuelva los últimos periods periodos que terminan en el periodo de now, del más viejo al más nuevo. Límites de periodo según la zona horaria del negocio: día desde las 00:00, semana desde el primer día de la semana del calendario con el idioma es_MX (usa la propiedad firstWeekday del calendario configurado con ese idioma), mes desde el día 1. El periodo actual está en curso: su fin es now. Para cada periodo: el uso por fuente es la suma de las cantidades de los descuentos de pedido activos (kind orderUse) cuyo occurredAt cae dentro del periodo, agrupada por el presentationId del movimiento (los descuentos anteriores a K13 quedan en la fuente nula); el nivel por fuente es stockBySource con asOf igual al fin del periodo, y los niveles negativos de la fuente nula se muestran tal cual (no los recortes: eso lo decide la pantalla). Las fuentes que no aparecen en ningún periodo ni con uso ni con nivel distinto de cero se omiten; la fuente nula aparece solo si tiene uso o nivel distinto de cero en algún periodo.
4. Rendimiento: no recalcules desde cero el recorrido de movimientos más de una vez por periodo; para 12 a 14 periodos y miles de movimientos debe responder al instante (haz una prueba con unos 2,000 movimientos que verifique que termina razonablemente rápido, por ejemplo con un límite de un par de segundos).
5. Pruebas nuevas (suite nueva al final de InventoryRulesTests.swift, solo agregar): serie por día, por semana y por mes con límites correctos en la zona America/Mexico_City (incluye un movimiento cerca de la medianoche y otro en el cambio de mes); el uso por fuente con compras de dos marcas y descuentos de pedido de cada una; el nivel al cierre de cada periodo coincide con stockBySource con asOf igual al fin del periodo; la suma de los niveles de las fuentes en cada periodo es igual al stockOnHand de los movimientos hasta esa fecha; un descuento anterior a K13 cae en la fuente nula; un periodo sin movimientos conserva el nivel del periodo anterior y uso cero; un ingrediente sin movimientos devuelve puntos vacíos sin fallar; los movimientos borrados (con deletedAt) no cuentan; stockBySource sin asOf sigue idéntico (compara contra un escenario existente); y la prueba de rendimiento.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, schema_version, respaldos congelados, docs/backup-format.md, todas las demás reglas y consultas, y toda la app iOS.

Criterios de aceptación: swift test en ios/KitchenKit pasa completo (con DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer), incluidas las pruebas existentes sin editar. No corras xcodebuild ni el simulador.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
