# I71 · Base de idiomas en la app: formatos y unidades

Bloque I71 · rama ingles-3.0 · después de auditar K17, solo.

### PROMPT PARA GEMINI — copiar desde aquí

Lee GEMINI.md y docs/agy/_ingles.md. Objetivo: un solo lugar decide formatos de fecha, número y dinero según el idioma, y la app tiene su catálogo de textos. En español todo se ve igual que hoy.

Excepción autorizada a la regla de GEMINI.md sobre Core y Design, solo para este bloque.

Alcance cerrado, bajo ios/aye-kitchen/aye-kitchen: Core/Format/Money.swift, Core/Format/Quantity.swift, Core/Support/AppInfo.swift, Core/Support/AppTheme.swift, Core/Network/APIError.swift, Design/DraftRestoredBanner.swift, archivos nuevos Localizable.xcstrings e InfoPlist.xcstrings; y, solo para cambiar el locale es_MX, los archivos de Features que lo tengan (búscalos todos: Home, Catalog, Finance, Settings).

Ya existe: KitchenLocale.locale y KitchenLocale.language, KitchenUnit.displayName, displayAbbreviation y BaseUnit.symbol (K17, módulo KitchenDomain).

1. Crea Localizable.xcstrings con idioma fuente es, vacío. Crea InfoPlist.xcstrings con las llaves NSCameraUsageDescription y NSLocationWhenInUseUsageDescription, con el español exacto que hoy está en el proyecto y su inglés. No toques project.pbxproj.
2. Reemplaza cada aparición de es_MX en la app por KitchenLocale.locale.
3. Los formatos con patrón fijo en español (por ejemplo "EEEE d" en HomeView) pasan a plantillas localizadas que en español den el mismo resultado visible que hoy.
4. Money.format conserva su firma y su moneda por defecto. Money.formatPerUnit devuelve en inglés "per kg", "per liter" y "per piece" mediante frases completas traducibles que incluyan el importe.
5. Quantity.parse no cambia. UnitName.plural usa las reglas actuales cuando el idioma es español; en inglés usa reglas inglesas simples (agrega s; es después de s, x, ch y sh; y precedida de consonante cambia a ies; las abreviaturas no cambian) y pluraliza la última palabra del nombre, o la anterior a "of" si la hay. La cantidad exactamente 1 va en singular.
6. Haz traducibles los textos de APIError, de AppTheme.title y de DraftRestoredBanner.

Criterios de aceptación: no queda ningún es_MX en ios/aye-kitchen; en español los textos y formatos son idénticos a los de hoy.

Si algo choca con el alcance (una prueba, un tipo, un archivo que no está en la lista), detente y pregunta; no cambies código fuera del alcance. No compiles la app de iOS. No dejes scripts auxiliares; si creas uno, bórralo. No reviertas cambios que veas en archivos fuera de tu alcance: puede haber otro agente trabajando.

### FIN DEL PROMPT PARA GEMINI
