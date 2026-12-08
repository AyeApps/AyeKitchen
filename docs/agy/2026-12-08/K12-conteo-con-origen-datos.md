# K12 — Datos: explicar de dónde sale la diferencia de un conteo

Bloque K12, rama main, lógica compartida (KitchenKit). Corre en paralelo con I57 (solo interfaz, otros archivos). I58 (pantalla del conteo con origen) espera a que K12 e I57 estén auditados. Lo ejecuta un subagente Sonnet. Pedido del usuario (2026-12-08): al contar, que la app deje decir de dónde sale el extra; por ejemplo, si contaste 20 de más, poner que 10 te los dieron de más a granel y 10 sobraron de la marca Hershey's. Decisión de diseño de Claude: la explicación es opcional, no cambia lo que la app cree que tienes (el conteo sigue guardando la diferencia total) y se guarda como una lista opcional dentro del movimiento de conteo.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: que un movimiento de conteo pueda guardar, además de la diferencia total, una lista opcional de orígenes que explican esa diferencia. Cada origen dice cuánto, por qué motivo y, si aplica, de qué marca (o ninguna = a granel).

IMPORTANTE, integridad de datos: ya hay personas usando la app con datos reales. Lee primero la sección "Integridad de los datos" de /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/GEMINI.md y obedécela por encima de este spec. Solo se AGREGAN campos opcionales: no se renombra ni se quita nada, schema_version sigue en 1, ninguna prueba existente se edita, ningún respaldo congelado existente se toca y nada reescribe movimientos ya guardados.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/KitchenKit/Sources/KitchenDomain/Entities.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/KitchenKit/Sources/KitchenDomain/Rules/InventoryRules.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/KitchenKit/Tests/KitchenDomainTests/InventoryRulesTests.swift (solo agregar pruebas al final)
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/KitchenKit/Tests/KitchenDomainTests/FrozenBackupTests.swift (solo agregar una prueba)
- Archivo nuevo: /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/KitchenKit/Tests/KitchenDomainTests/Fixtures/backup_v1_2026-12-08b.json
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/docs/backup-format.md
Nada más. No toques la carpeta de la app iOS (aye-kitchen/aye-kitchen).

Puntos de integración ya verificados:
- StockMovement en Entities.swift tiene, entre otros, kind, quantity (con signo, en unidad base), countedQuantity, presentationId, packages, supplierId (K11, opcional), note y las fechas, con un inicializador de valores por defecto (supplierId al final). StockMovementKind es un struct abierto con rawValue.
- recordCount en InventoryRules.swift recibe ingredientId, counted (texto), unitId opcional, occurredAt, note y ctx; calcula la diferencia contra stockOnHand y guarda quantity (la diferencia, con signo) y countedQuantity. Lo llaman StockMovementModel.save (hoja de conteo) y pruebas. Debe seguir funcionando igual sin el parámetro nuevo.
- recordAdjustment y recordPurchase (K11) usan parseAndConvertToBase para convertir cantidades con unidad a unidad base, y validan que una marca esté activa y sea del ingrediente con el error de referencia inválida "Esa marca no es de este ingrediente".
- El respaldo usa snake_case automático; el servidor solo valida schema_version. Fixture de referencia: Fixtures/backup_v1_2026-12-08.json (solo se LEE).

Requisitos:
1. Entities.swift: un struct nuevo StockSource (Codable, Sendable, Hashable) con motivo (un struct abierto con rawValue, igual que StockMovementKind, con valores conocidos "given_extra" = me dieron de más, "leftover" = me sobró, "waste" = merma, "used" = lo usé, "other" = otro), presentationId opcional (nulo = a granel o sin marca), quantity (texto decimal en unidad base, siempre positivo, es la magnitud) y note opcional. StockMovement gana el campo opcional sources (lista de StockSource, nulo por defecto), al final del inicializador con valor por defecto. Un respaldo sin ese campo se lee con nulo y al volver a guardarlo no inventa valores.
2. recordCount gana el parámetro opcional sources: una lista de entradas con motivo, presentationId opcional, quantity (texto) y unitId opcional, y note opcional (usa un struct público de entrada propio, por ejemplo CountSourceInput, para no mezclar con el guardado). Reglas: si la diferencia calculada es cero y vienen orígenes, error de valor inválido ("No hay diferencia que explicar"); cada cantidad se convierte a unidad base con parseAndConvertToBase y debe ser mayor que cero; cada marca debe ser activa y del ingrediente; la suma de las cantidades no puede pasar de la magnitud de la diferencia (si pasa, error de valor inválido con mensaje en español); si la suma es menor, lo que falta queda sin explicar y es válido; una lista vacía equivale a nulo. Los motivos deben ser coherentes con el signo de la diferencia: given_extra y leftover solo con diferencia positiva; waste y used solo con diferencia negativa; other con cualquiera (si no, error de valor inválido). Se guarda en el movimiento como sources con la cantidad en unidad base, positiva.
3. La diferencia y countedQuantity se guardan exactamente igual que hoy; sources no cambia lo que se cree que tienes.
4. Respaldo congelado nuevo: Fixtures/backup_v1_2026-12-08b.json, partiendo de una COPIA del contenido de backup_v1_2026-12-08.json con un conteo que tenga una diferencia positiva explicada con dos orígenes (uno a granel con motivo given_extra y otro con una marca con motivo leftover) y otro conteo con diferencia negativa explicada con un origen waste. En FrozenBackupTests agrega UNA prueba nueva con los valores clave de este archivo.
5. docs/backup-format.md: documenta sources (opcional, fechado 2026-12-08, sin subir schema_version) en la línea de stock_movements.
6. Pruebas nuevas (solo agregar): conteo con orígenes que suman la diferencia; con suma menor; con suma mayor (rechazado); motivo incoherente con el signo (rechazado); orígenes con diferencia cero (rechazado); marca de otro ingrediente (rechazada); cantidad cero o negativa (rechazada); conteo sin orígenes igual que antes; leer un respaldo viejo da sources nulo; el stockOnHand después del conteo con orígenes es el mismo que sin orígenes.

Ya existe y no debe cambiar: todo lo demás de Entities.swift, KitchenData.swift, CodingKeys, schema_version, respaldos congelados existentes, recordPurchase, recordAdjustment, recordStockOut, consumeOrderStock y completeShoppingTrip con sus pruebas, y toda la app iOS.

Criterios de aceptación: swift test en ios/KitchenKit pasa completo (con DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer), incluidas las pruebas existentes sin editar. No corras xcodebuild ni el simulador.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
