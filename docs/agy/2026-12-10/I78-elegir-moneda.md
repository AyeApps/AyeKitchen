# I78 · Elegir la moneda del negocio

Bloque I78 · rama ingles-3.0 · solo, después de I77. Lo ejecuta un subagente Sonnet. El formato de datos no cambia: `settings.currency` ya existe y ya se respalda.

### PROMPT PARA GEMINI — copiar desde aquí

Lee GEMINI.md (sobre todo "Integridad de los datos"), DESIGN.md y docs/agy/_ingles.md. Objetivo: la persona elige su moneda y todos los importes de la app la usan. Quien hoy usa pesos ve exactamente lo mismo que antes. Cambiar la moneda no convierte ningún importe: solo cambia el símbolo.

Excepción autorizada a la regla de GEMINI.md sobre Core y Design, solo para este bloque.

Alcance cerrado:
- Nuevo ios/KitchenKit/Sources/KitchenDomain/KitchenCurrency.swift y su prueba nueva KitchenCurrencyTests.swift.
- Bajo ios/aye-kitchen/aye-kitchen: Core/Format/Money.swift, Core/Local/LocalStore.swift, Features/Settings/BusinessSettingsView.swift, Features/Onboarding/BusinessSetupView.swift, Features/Catalog/CatalogFilterSheet.swift, Features/Catalog/CatalogView.swift, Features/Catalog/IngredientFormView.swift, Features/Finance/ExpenseFormView.swift, Features/Recipes/AddExtraCostSheet.swift, Features/Orders/CurrencyMath.swift, cualquier otro archivo que muestre o quite el signo de pesos escrito a mano (búscalos y repórtalos), y Localizable.xcstrings solo para las llaves nuevas.

Ya existe y no cambia: Settings.currency en Entities.swift (3 letras, por defecto "MXN"; no cambies ese valor por defecto), la validación de updateSettings en SettingsRules.swift, Money.format(cents:currency:) con unas 100 llamadas que no pasan la moneda, KitchenLocale.locale, el dinero en centavos enteros.

1. KitchenCurrency define la lista de monedas ofrecidas, todas de dos decimales: MXN, USD, CAD, EUR, GBP, GTQ, PEN, DOP, ARS, BRL. Para cada una da el código, el símbolo corto y el nombre visible traducible. Da también una función que formatea centavos con un código y un locale usando la presentación corta del símbolo, de modo que en es_MX con MXN el resultado sea idéntico al de hoy y en en_US con USD o MXN salga solo el signo de pesos, sin prefijo de país. Un código guardado que no esté en la lista se formatea igual, sin fallar.
2. Money.format usa por defecto la moneda del negocio, no "MXN". Como Money no está aislado al actor principal, la moneda actual se guarda en un valor seguro entre hilos que LocalStore actualiza al cargar los datos, después de cada cambio y después de restaurar o borrar. Las llamadas existentes no se editan.
3. Reemplaza cada signo de pesos escrito a mano (campos de precio, el precio corto del catálogo) por el símbolo de la moneda actual. Las funciones que leen lo que escribe la persona quitan el símbolo actual además del signo de pesos.
4. En Ajustes del negocio el campo Moneda deja de ser de solo lectura: es un selector con la lista, mostrando nombre y código. Si la moneda guardada no está en la lista, aparece también para no cambiarla sin querer. Debajo, el texto: "Cambiar la moneda no convierte tus precios, solo cambia el símbolo." Al guardar se envía la moneda elegida; hoy se envía "MXN" fijo y eso se quita.
5. En la configuración inicial (negocio nuevo) agrega el mismo selector. Viene preseleccionada la moneda de la región del iPhone si está en la lista, y MXN si no. Solo aplica a instalaciones nuevas: nada cambia la moneda de datos que ya existen.
6. Agrega al catálogo las llaves nuevas con su inglés.
7. Si alguna pantalla guarda en memoria un importe ya formateado y no se refresca al cambiar la moneda, repórtalo.

Pruebas: formato de MXN en es_MX igual al actual, USD y MXN en en_US, EUR, un código fuera de la lista, y que todas las monedas de la lista tienen símbolo y nombre. swift test completo pasa sin editar pruebas existentes, incluidas FrozenBackupTests y LocalizationCatalogTests.

Si algo choca con el alcance (una prueba, un tipo, un archivo que no está en la lista), detente y pregunta; no cambies código fuera del alcance. No compiles la app de iOS. No dejes scripts auxiliares; si creas uno, bórralo.

### FIN DEL PROMPT PARA GEMINI
