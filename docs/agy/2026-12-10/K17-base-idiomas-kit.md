# K17 · Base de idiomas en KitchenKit

Bloque K17 · rama ingles-3.0 · va primero, solo. Claude no dejó esqueleto.

### PROMPT PARA GEMINI — copiar desde aquí

Lee GEMINI.md y docs/agy/_ingles.md. Objetivo: KitchenKit puede mostrar sus textos en inglés sin cambiar nada en español.

Alcance cerrado: ios/KitchenKit/Package.swift; archivos nuevos ios/KitchenKit/Sources/KitchenDomain/KitchenLocale.swift, ios/KitchenKit/Sources/KitchenDomain/UnitDisplay.swift y ios/KitchenKit/Sources/KitchenDomain/Localizable.xcstrings; los archivos de Sources/KitchenDomain/Rules (menos IngredientSuggestions.swift), Costing/CostingIndex.swift y Notifications/ReminderPlanner.swift; pruebas nuevas en ios/KitchenKit/Tests/KitchenDomainTests/KitchenLocaleTests.swift. Excepción autorizada: no se tocan Entities.swift, KitchenData.swift ni SystemUnits.swift.

Ya existe y no cambia: DomainError (casos y códigos), SystemUnits (ids, nombres y abreviaturas en español), KitchenData.catalogGroupKey con su locale fijo (es una clave de comparación, no un formato).

1. En Package.swift declara defaultLocalization "es" y agrega Localizable.xcstrings como recurso procesado del target KitchenDomain.
2. Crea el catálogo con idioma fuente es. Incluye la llave kitchen.language con valor es en español y en en inglés.
3. Crea el tipo público KitchenLocale con: language, que lee la llave kitchen.language del bundle del módulo y devuelve "en" solo si vale en, y "es" en cualquier otro caso (así swift test, que no compila catálogos, siempre da español); y locale, que es en_US para inglés y es_MX para español.
4. En UnitDisplay.swift agrega, como extensiones públicas: en KitchenUnit, displayName y displayAbbreviation; en BaseUnit, symbol. Cada una recibe el idioma como parámetro con valor por defecto KitchenLocale.language. Para unidades del sistema (SystemUnits.isSystem) en inglés devuelven los nombres y abreviaturas inglesas del glosario (g, kg, lb, oz, ml, l y fl oz igual; tz es cup, cda es tbsp, cdta es tsp, pz es pc, doc es doz). Para unidades creadas por la persona devuelven lo guardado. En español devuelven exactamente lo de hoy.
5. Envuelve con String(localized:, bundle: .module) todos los textos visibles del alcance: los detail de cada DomainError, los títulos y cuerpos de ReminderPlanner, y las etiquetas que devuelven las consultas. Donde un mensaje interpola un nombre de unidad o una unidad base, usa displayName o symbol.
6. Reemplaza el locale fijo es_MX de ReminderPlanner (hora) y de stockTimeline en InventoryQueries por KitchenLocale.locale.
7. No localices notas ni textos que una regla guarde en los datos. Si encuentras una regla que guarda un texto en español dentro de un registro, déjalo igual y repórtalo.

Pruebas nuevas: language es "es" en pruebas; displayName y symbol en "en" para cada unidad del sistema; en "es" coinciden con lo guardado; una unidad propia no cambia en ningún idioma. Todas las pruebas existentes pasan sin editarse (swift test en ios/KitchenKit).

Al terminar, reporta la lista de textos que localizaste por archivo y cualquier texto que hayas dejado sin traducir con su motivo. Las traducciones al inglés no las escribes tú (bloque I77), salvo kitchen.language.

Si algo choca con el alcance (una prueba, un tipo, un archivo que no está en la lista), detente y pregunta; no cambies código fuera del alcance. No compiles la app de iOS. No dejes scripts auxiliares; si creas uno, bórralo. No reviertas cambios que veas en archivos fuera de tu alcance: puede haber otro agente trabajando.

### FIN DEL PROMPT PARA GEMINI
