# I52 — Contar lo que tengo con varias líneas (sueltos + paquetes por marca, con medios)

Bloque I52, rama main. Un solo bloque, sin paralelos. Claude ya dejó hecho: el arreglo de las hojas de inventario (commit 0dc6105). Lo ejecuta un subagente Sonnet. No cambia el formato de datos: un conteo se sigue guardando como un solo movimiento de tipo conteo con la cantidad total en unidad base.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: en la hoja "Contar lo que tengo" (modo conteo de StockMovementSheet), en vez de una sola cantidad con una sola unidad, la persona arma una lista de líneas que se suman. Cada línea es de uno de dos tipos. Tipo suelto: una cantidad con su unidad, por ejemplo 500 g o 300 ml, y admite decimales. Tipo paquetes: una marca (presentación ya registrada del ingrediente) y un número de paquetes que admite medios, por ejemplo 2 paquetes de Zulka de 1 kg, o 0.5 paquete. Debajo de las líneas se muestra el total ya convertido a la unidad base, y ese total es lo que se guarda como conteo. Ejemplo: azúcar con 500 g sueltos de la tienda más 2 paquetes de Zulka de 1 kg da 2,500 g.

Archivos permitidos (rutas completas desde la raíz del repo, y nada más):
- ios/KitchenKit/Sources/KitchenDomain/Rules/InventoryRules.swift
- ios/KitchenKit/Tests/KitchenDomainTests/InventoryRulesTests.swift
- ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementModel.swift
- ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementSheet.swift
- Un archivo nuevo opcional en ios/aye-kitchen/aye-kitchen/Features/Catalog/ para la fila de línea de conteo, si la hoja queda demasiado larga.

Puntos de integración ya verificados en el código:
- En InventoryRules.swift existe recordCount con los parámetros ingredientId, counted (texto), unitId opcional, occurredAt, note y ctx. Convierte con parseAndConvertToBase y guarda la diferencia contra stockOnHand y la cantidad contada en unidad base. No cambia y no debe cambiar su comportamiento: los conteos de una sola cantidad que ya existen siguen funcionando igual.
- recordPurchase calcula un paquete como la cantidad de packageQuantity de la presentación (texto decimal en unidad base) usando Qty.decimal. Los paquetes grandes con packCount y packItemQuantity ya traen su packageQuantity total, así que el total de un paquete siempre es packageQuantity.
- StockMovementModel ya expone presentations (las marcas activas del ingrediente), unitOptions y selectedUnitId, quantityText, noteText, occurredAt, errorMessage, canSave, save() y didSave.
- El modo count hoy usa countFields en StockMovementSheet con un KitchenTextField y un InventoryUnitPicker. Los modos purchase y out no deben cambiar.

Requisitos:
1. En InventoryRules.swift agrega una función pura de KitchenData que reciba el ingrediente, una lista de líneas sueltas (cantidad en texto y unitId) y una lista de líneas de paquetes (presentationId y número de paquetes como texto decimal) y devuelva el total en unidad base como Decimal. Reglas: cada línea suelta se convierte con parseAndConvertToBase; cada línea de paquetes valida que la marca esté activa y sea del ingrediente (si no, el mismo error invalidReference de recordPurchase) y multiplica los paquetes por packageQuantity; los paquetes aceptan decimales mayores que cero y hasta 10,000, con medios y cuartos válidos; no se aceptan negativos; el total puede ser cero solo si el usuario puso al menos una línea con cero (contar cero es válido hoy y debe seguir siéndolo).
2. recordCount no cambia. El modelo suma las líneas con la función nueva y llama a recordCount con el total en texto usando Qty.text y la unidad base del ingrediente. Verifica en parseAndConvertToBase cómo se interpreta un unitId nulo o el id de la unidad base y usa lo correcto; si no queda claro, detente y pregunta.
3. En StockMovementModel, solo para el modo count, reemplaza la cantidad única por una lista de líneas. Arranca con una línea suelta vacía con la unidad por defecto (así el flujo simple de siempre se ve igual). Hay métodos para agregar una línea suelta, agregar una línea de paquetes (solo si el ingrediente tiene marcas) y quitar una línea (siempre queda al menos una). canSave exige que haya al menos una línea con valor válido y que ninguna línea con texto sea inválida. Expón el total en unidad base como texto ya formateado con la unidad ("Total: 2,500 g") para la vista, y que la frase "La app cree que tienes X" siga mostrándose.
4. En StockMovementSheet, countFields muestra las líneas: la suelta con campo de cantidad (teclado decimal) y el selector de unidad que ya existe; la de paquetes con selector de marca (nombre de la marca y tamaño de su paquete, como ya lo muestra presentationOptionLabel) y un paso de medio en medio paquete que además deja escribir el número (botón menos, el número, botón más, en pasos de 0.5, mínimo 0.5). Botón "Agregar cantidad suelta" y botón "Agregar paquetes" (este último oculto si no hay marcas). Cada línea se puede quitar. Debajo, el total en una fila destacada. Mantén los estilos kitchen existentes, textos en español de México, Dynamic Type grande sin recortes, VoiceOver con etiquetas claras ("Paquetes de Zulka 1 kg, 2") y respeta reduceMotion como el resto de la hoja.
5. La nota y la fecha siguen igual.
6. Pruebas en InventoryRulesTests.swift: suelto más paquetes da la suma correcta (500 g más 2 paquetes de 1 kg igual 2,500 g); medio paquete (0.5 de 1 kg igual 500 g); mezcla de unidades sueltas (300 ml más 3 paquetes de 1 l igual 3,300 ml); marca de otro ingrediente rechazada; marca inactiva rechazada; paquetes en cero o negativos rechazados; cero total válido con una línea en cero; el conteo de una sola cantidad existente sigue pasando sin cambios. Todas las pruebas existentes deben seguir pasando sin editarlas.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, los respaldos congelados, StockMovement, recordPurchase, recordStockOut, stockOnHand, y los modos compra y salida de la hoja. Nada reescribe movimientos ya guardados.

Criterios de aceptación: swift test en ios/KitchenKit pasa completo incluido FrozenBackupTests. En la hoja, azúcar con 500 g sueltos y 2 paquetes de Zulka de 1 kg muestra Total 2,500 g, y al guardar el inventario del ingrediente queda en 2,500 g con un solo movimiento de conteo. Medio paquete funciona. Un ingrediente sin marcas no muestra el botón de paquetes. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
