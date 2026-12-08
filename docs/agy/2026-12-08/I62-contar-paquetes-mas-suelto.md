# I62 — Contar: paquetes más un extra suelto en la misma marca

Bloque I62, rama main. Va después de I61 (ya auditado y commiteado). Un solo bloque, sin paralelos. Lo ejecuta un subagente Sonnet. Pedido del usuario (2026-12-08): al contar una marca, poder poner paquetes y además un extra suelto, por ejemplo 2 paquetes de 1 kg y 200 g sueltos, sin tener que calcular el decimal.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: en el conteo guiado, cada fila de marca permite escribir los dos a la vez: un número de paquetes y una cantidad suelta con su unidad. Lo contado de esa fila es paquetes por tamaño del paquete más lo suelto. Ejemplo: 2 paquetes de 1 kg más 200 g sueltos cuentan 2,200 g.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementModel.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementSheet.swift
Nada más. No toques KitchenKit.

Puntos de integración ya verificados en el código:
- StockMovementModel.swift tiene el struct CountRow con presentationId (nulo = a granel o sin marca), expected, isApproximate, quantityText, unitId, byPackages (verdadero = se cuenta por paquetes en vez de por cantidad) y packagesText. countValue(_:) calcula lo contado de una fila: con byPackages y marca, paquetes por el tamaño del paquete de la marca (packageQuantity); si no, la cantidad convertida a unidad base con la unidad de la fila; vacío significa sin contar. countedBase, countBySourceInputs, countTotalInBase y countDifference dependen de countValue y no deben cambiar de significado. Hay un paso de medio paquete (alrededor de las líneas 319 a 321) y la etiqueta de VoiceOver de cada fila.
- StockMovementSheet.swift: countRowView (alrededor de la línea 583) dibuja cada fila con el nombre de la fuente, "Deberías tener X", el interruptor "Contar por paquetes" (solo en marcas), el campo de cantidad con selector de unidad o el control de paquetes (menos, número, más), y la diferencia con signo.
- recordCount recibe una entrada por fila con la cantidad en unidad base, así que el guardado no cambia: solo cambia cómo se calcula lo contado de la fila.

Requisitos:
1. Modelo: en filas de marca, lo contado es la suma de dos partes opcionales: paquetes por el tamaño del paquete y la cantidad suelta convertida a unidad base. Si ambas están vacías, la fila está sin contar (se queda igual). Si solo una tiene valor, cuenta esa. Si alguna tiene texto inválido (no numérico, negativo, paquetes mayores a 10,000), la fila es inválida. Los paquetes admiten decimales y medios. Las filas de a granel (sin marca) no cambian: solo cantidad suelta.
2. Quita el interruptor "Contar por paquetes" y la propiedad byPackages, que ya no hacen falta (actualiza todas sus referencias, incluida la etiqueta de VoiceOver y las vistas previas). La fila de marca muestra siempre dos controles: "Paquetes" (campo numérico con menos y más en pasos de 0.5, como el actual, que parte vacío) y "Más suelto" (cantidad decimal con selector de unidad, como el campo de cantidad actual). Con Dynamic Type grande los dos pasan en vertical.
3. Debajo de la fila de marca, cuando hay algo escrito, una línea de resumen que muestra la cuenta, por ejemplo "2 paquetes de 1,000 g + 200 g = 2,200 g" (con el tamaño del paquete y las unidades base como el resto de la hoja; si solo hay paquetes, "2 paquetes de 1,000 g = 2,000 g"; si solo hay suelto, "200 g"). La diferencia con signo contra lo esperado sigue mostrándose.
4. VoiceOver: etiqueta clara por fila ("Hershey's, deberías tener 2,200 gramos, hay 2 paquetes más 200 gramos, 2,200 gramos en total, diferencia cero").
5. Estilo: estilos kitchen existentes, textos en español de México, reduceMotion respetado, texto sobre fondos accentSoft con accentTextDeep (nunca accentInk). Sin colores nuevos.
6. Vistas previas (DEBUG): actualiza las del conteo guiado para el nuevo diseño y agrega una con una marca con paquetes y suelto escritos.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, respaldos congelados, todo KitchenKit, la sección de orígenes de I58, los ajustes, la compra y el resto de la app.

Ejemplo que debe funcionar: marca con paquete de 1,000 g; escribes 2 en Paquetes y 200 en Más suelto (unidad g); la fila cuenta 2,200 g; el total y la diferencia del conteo la incluyen; al guardar, el conteo por fuente de esa marca queda en 2,200 g. Solo suelto (150 g) cuenta 150 g; solo paquetes (1.5) cuenta 1,500 g.

Criterios de aceptación: el ejemplo funciona; una fila con paquetes vacíos y suelto vacío se queda igual; texto inválido en cualquiera de los dos impide guardar. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
