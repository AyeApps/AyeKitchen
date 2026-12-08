# I66 — Contar: que tocar menos o más no cuente un cero por accidente

Bloque I66, rama main. Un solo bloque, sin paralelos. Lo ejecuta un subagente Sonnet. Origen: capturas del usuario (2026-12-08) del conteo guiado. En una marca con "Deberías tener 1,000 ml" (un paquete de 1,000 ml), el campo Paquetes mostraba 0 sin que la persona hubiera escrito un número: al tocar el botón de menos sobre el campo vacío, el campo pasó a "0", la fila contó 0 ml y apareció "Te faltan 1,000 ml". La cuenta es coherente con las reglas, pero la interfaz la provocó sin avisar. Solo interfaz: no cambia datos ni reglas.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: quitar las trampas del conteo guiado: que los botones de menos y más partan de lo esperado y no de cero, que el campo vacío muestre lo esperado como sugerencia, que contar cero sea siempre una acción consciente con aviso, que haya un atajo "Igual" por fila y que el texto de ayuda sobre lo aproximado solo salga cuando aplica.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementModel.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementSheet.swift
Nada más. No toques KitchenKit.

Puntos de integración ya verificados:
- En StockMovementModel, CountRow tiene presentationId (nulo = a granel o sin marca), expected (Decimal en unidad base), isApproximate, quantityText, unitId y packagesText. stepPackages(rowId:by:) toma el valor actual de packagesText (cero si está vacío), le suma o resta el paso y escribe el resultado, con mínimo 0: por eso tocar menos sobre un campo vacío escribe "0". countValue(_:) trata un texto escrito (incluido "0") como contado; vacío significa sin contar (se queda igual). countedBase usa lo esperado para filas vacías.
- En StockMovementSheet, countPackagesControls dibuja los botones de menos y más y el TextField "Paquetes" (placeholder "Paquetes"); la fila de a granel y el campo "Más suelto" usan campos de cantidad con selector de unidad; hay una nota de ayuda sobre filas aproximadas ("Si lo esperado dice aprox., ...") y el botón "Agregar origen" de la sección de I58.
- El tamaño de un paquete de una marca es packageQuantity de la presentación (texto en unidad base); hay helpers privados packageSize(_:) y countParts(_:) en el modelo.

Requisitos:
1. Pasos que parten de lo esperado: cuando el campo Paquetes está vacío y la persona toca menos o más, el valor inicial para el paso es lo esperado de la fila expresado en paquetes (esperado entre tamaño del paquete), redondeado al medio paquete más cercano, y a ese valor se le aplica el paso. Ejemplo: esperado 1,000 ml con paquete de 1,000 ml, tocar menos deja 0.5 (no 0) y tocar más deja 1.5. Si el esperado es cero o la marca no tiene tamaño válido, se parte de cero como hoy. Con valor ya escrito, el paso funciona como hoy.
2. Sugerencia en el campo vacío: el placeholder del campo Paquetes muestra lo esperado en paquetes (por ejemplo "1" o "0.5") en lugar de la palabra "Paquetes" (la palabra queda como etiqueta visible arriba del campo, como ya está), y el placeholder de "Más suelto" y de "Hay" muestra la cantidad esperada en la unidad base. Son solo sugerencias en color tenue: un campo con placeholder sigue siendo vacío y se queda igual.
3. Atajo "Igual" por fila: un botón de texto discreto "Igual" en cada fila (a la derecha del nombre de la fuente) que escribe en la fila exactamente lo esperado (en paquetes enteros o medios más suelto cuando la fuente es una marca con tamaño de paquete y el esperado se puede expresar así; si no, en la cantidad suelta en unidad base). Si la fila ya tiene algo escrito, el botón cambia a "Borrar" y vuelve la fila a vacía. Etiqueta de VoiceOver clara ("Dejar <fuente> igual a lo esperado" / "Borrar lo escrito de <fuente>").
4. Cero consciente: cuando una fila tiene algo escrito que suma cero y lo esperado es mayor que cero, la fila muestra debajo, en el color de aviso del diseño (warningText), "Escribiste 0: se guardará que ya no tienes <fuente>." con un botón de texto "Deshacer" que vacía la fila. Esto no impide guardar.
5. Ayuda de aproximados: la nota "Si lo esperado dice aprox., ..." solo se muestra cuando alguna fila visible tiene isApproximate verdadero. Si ninguna lo es, no aparece.
6. Botón "Agregar origen" de la sección de I58: debe verse como botón (texto en el color de acento con icono de más a la izquierda y área táctil de al menos 44 puntos), no como texto suelto.
7. Texto de la fila de marca: debajo de "Deberías tener X" agrega, cuando el tamaño del paquete es válido y el esperado es mayor que cero, el equivalente en paquetes entre paréntesis en inkMuted, por ejemplo "Deberías tener 2,500 ml (2.5 paquetes de 1,000 ml)".
8. No cambies el guardado, countValue, countedBase, countBySourceInputs ni ninguna regla de cálculo: solo cómo se escribe en las filas y qué se muestra.
9. Accesibilidad y estilo: estilos kitchen existentes, textos en español de México, Dynamic Type grande sin recortes, reduceMotion respetado. Texto sobre fondos accentSoft con accentTextDeep, nunca accentInk. Sin colores nuevos.
10. Vistas previas (DEBUG): actualiza las del conteo guiado para el nuevo diseño y agrega una con una fila con "Escribiste 0".

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, respaldos congelados, todo KitchenKit, las hojas de compra y ajustes y el resto de la app.

Criterios de aceptación: con una marca de esperado 1,000 ml y paquete de 1,000 ml, abrir Contar y tocar menos deja 0.5 paquetes (no 0) y la diferencia es de menos 500 ml; el botón "Igual" deja la fila en 1 paquete con diferencia cero; escribir 0 a mano muestra el aviso "Escribiste 0..." con "Deshacer"; sin filas aproximadas no sale la nota de aproximados; "Agregar origen" se ve como botón. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
