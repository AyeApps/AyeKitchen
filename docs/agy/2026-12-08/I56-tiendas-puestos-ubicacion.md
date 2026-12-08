# I56 — Tiendas y puestos: tipo, zona, notas y pin con GPS

Bloque I56, rama main. Va DESPUÉS de K11 auditado (usa createSupplier y updateSupplier con los campos nuevos). Corre en paralelo con I55 (alcances disjuntos). Lo ejecuta un subagente Sonnet. Claude agrega después la llave de permiso de ubicación en el proyecto Xcode: el agente NO toca el archivo del proyecto (project.pbxproj) ni Info.plist.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: que cada tienda o puesto pueda tener un tipo (Tienda o Puesto), una zona o mercado ("Mercado de la Cruz"), notas ("el puesto de la esquina con la calle principal") y un pin del mapa tomado con el GPS del teléfono al tocar un botón, con vista de mapa pequeña y botón para abrirlo en Mapas.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/SuppliersView.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StorePickerField.swift (solo la apariencia del menú; su inicializador y su Binding no cambian)
- Archivos nuevos: /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/SupplierFormView.swift y /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Core/Support/LocationService.swift
Nada más. I55 modifica en paralelo IngredientInventorySection, StockMovementSheet, StockMovementModel y StockHistoryView: no los toques.

Puntos de integración ya verificados:
- SuppliersView.swift tiene SuppliersModel (suppliers, createSupplier, renameSupplier, deleteSupplier, errorMessage) y una lista donde tocar una fila abre hoy una alerta de renombrar, con alertas para agregar y confirmación para borrar (deslizar). El título es "Tiendas" y el botón de agregar es AddToolbarButton con la etiqueta "Agregar tienda".
- StorePickerField.swift muestra el selector con "Sin tienda", la lista y "Nueva tienda…" (alerta con solo el nombre). Lo usan BrandFormView, el formulario de gastos y, en I55, la hoja de compras.
- Después de K11, en KitchenKit: Supplier tiene tipo (struct abierto con "store" y "stall"), zona (texto, hasta 100 caracteres), latitud y longitud (juntas o ninguna; latitud de -90 a 90 y longitud de -180 a 180); createSupplier y updateSupplier las aceptan opcionales y updateSupplier permite limpiarlas; CatalogSupplier las expone. Antes de programar lee las firmas reales en ios/KitchenKit/Sources/KitchenDomain/Rules/CatalogRules.swift y Entities.swift y úsalas tal cual; si no existen, detente y pregunta.
- Core/Support ya contiene AppTheme.swift, SupportMail.swift y ReviewPrompt.swift (no los toques).
- El proyecto genera su Info.plist: el texto del permiso de ubicación (NSLocationWhenInUseUsageDescription) lo agrega Claude; tú no lo agregues.

Requisitos:
1. LocationService.swift: un servicio pequeño, anotado para el actor principal, que pide el permiso "al usar la app" y UNA sola lectura de ubicación (sin seguimiento continuo, sin segundo plano), con estados claros: sin pedir todavía, pidiendo, obtenida (latitud y longitud), permiso negado o restringido, y error. Expone una función para pedir la ubicación una vez y una forma de abrir los Ajustes del sistema cuando el permiso está negado (UIApplication.openSettingsURLString). No guardes nada por su cuenta.
2. SupplierFormView.swift: una hoja (sheet) de alta y edición de tienda o puesto, con: Nombre; control segmentado Tienda y Puesto; Zona o mercado (texto, con ayuda "Ej. Mercado de la Cruz"); Notas (varias líneas, hasta 500 caracteres, con ayuda "Ej. el puesto de la esquina con la calle principal"); y una sección Ubicación. En Ubicación: sin punto guardado, un botón "Usar mi ubicación" con una línea de ayuda "Estando ahí, toca el botón para guardar el punto en el mapa. Solo se usa en ese momento."; con punto guardado, un mapa pequeño (MapKit, solo lectura, con un pin) y los botones "Abrir en Mapas" (abre la app Mapas en ese punto con el nombre de la tienda) y "Quitar ubicación". Si el permiso está negado muestra una explicación breve y un botón "Abrir Ajustes". El punto nuevo solo se guarda al tocar Guardar en la hoja (Cancelar lo descarta). Al guardar llama a createSupplier o updateSupplier con los campos nuevos; los errores del dominio se muestran en la misma hoja con el estilo de error que usan otras hojas del catálogo. Latitud y longitud siempre se guardan juntas.
3. SuppliersView.swift: la lista muestra por fila el nombre, un icono por tipo (storefront para Tienda, tent para Puesto, y uno neutro si no tiene tipo), la zona como subtítulo y un indicador discreto (mappin) si tiene ubicación. Tocar una fila abre SupplierFormView en modo edición (reemplaza la alerta de renombrar y su estado). Agregar abre SupplierFormView en modo alta (reemplaza la alerta de nueva tienda). El estado vacío dice "Todavía no tienes tiendas ni puestos" con la descripción "Agrega dónde compras: Walmart, Costco, el mercado, el puesto de confianza…". El título pasa a "Tiendas y puestos", la búsqueda también encuentra por zona, y la etiqueta del botón de agregar pasa a "Agregar tienda o puesto". El borrado (deslizar y confirmar) se queda igual.
4. StorePickerField.swift: el título pasa a "Tienda o puesto", las opciones del menú muestran el nombre con la zona entre paréntesis si la tiene, "Sin tienda" pasa a "Sin tienda o puesto" y "Nueva tienda…" pasa a "Nueva tienda o puesto…" (la alerta rápida de solo nombre se conserva). El inicializador, el Binding a SupplierSelection y el comportamiento no cambian. SupplierSelection.displayName "Sin tienda" no se toca porque lo usan otras pantallas.
5. Accesibilidad y estilo: estilos kitchen existentes, textos en español de México, etiquetas de VoiceOver claras (por ejemplo "Ubicación guardada, abrir en Mapas"), Dynamic Type grande sin recortes, reduceMotion respetado. Texto sobre fondos accentSoft con accentTextDeep, nunca accentInk. Vistas previas para el modo DEBUG sin pedir permisos reales.
6. Privacidad: nunca registres ni imprimas coordenadas en consola, y no las incluyas en ningún texto de error.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, respaldos congelados, todo KitchenKit (no lo edites en este bloque), el proyecto Xcode y el resto de la app.

Criterios de aceptación: crear un puesto con zona, notas y ubicación desde el GPS y verlo en el mapa pequeño con "Abrir en Mapas"; quitar la ubicación; editar el tipo; el selector de tienda en marcas, gastos y compras muestra "Tienda o puesto" con la zona; negar el permiso no bloquea el guardado de una tienda sin ubicación. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
