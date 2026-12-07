Bloque I50 de aye-kitchen. Repo: `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen`, rama `main`. Corre solo. Pedido del usuario (2026-12-07): el saludo de Inicio dice "Hola, Cuenta" (sale del nombre de la cuenta Aye); quiere poder editar su nombre en Ajustes. Decisión de Claude: el nombre vive en los ajustes locales (`KitchenSettings.ownerName`, opcional, viaja en el respaldo); no se toca la cuenta Aye ni el servidor (el respaldo se guarda tal cual, comprimido, sin validar campos). De paso se corrige la fecha de Inicio, que sale "Lunes, 7 De Diciembre".

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I50 de AyeKitchen: "Tu nombre" en Ajustes para el saludo de Inicio, y fecha bien escrita.**

**Dónde trabajas.** Solo en el repo `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen`, rama `main`.

**Antes de escribir, lee completos:**
- `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/GEMINI.md`, en especial "Reglas de iOS": no compilas la app con xcodebuild ni abres el simulador; `swift test` dentro de `ios/KitchenKit` sí. Claude compila al auditar.
- `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/docs/backup-format.md` (reglas: llaves en snake_case, los cambios que solo agregan un campo opcional no suben `schema_version`, una app vieja debe poder leer el archivo nuevo y al revés).
- `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/docs/agy/_pantallas-locales.md`.

**Alcance cerrado (solo estos archivos):**
1. `ios/KitchenKit/Sources/KitchenDomain/Entities.swift`: solo `KitchenSettings`.
2. `ios/KitchenKit/Sources/KitchenDomain/Rules/SettingsRules.swift`.
3. `ios/KitchenKit/Tests/KitchenDomainTests/SettingsAndDashboardTests.swift`.
4. `ios/aye-kitchen/aye-kitchen/Features/Settings/BusinessSettingsView.swift`.
5. `ios/aye-kitchen/aye-kitchen/Features/Home/HomeView.swift`: solo el encabezado (`header`).
6. `docs/backup-format.md`: solo la línea de `settings` del documento.

**Lo que ya existe y no cambia:**
- `KitchenSettings` (Entities.swift) se guarda con `keyEncodingStrategy = .convertToSnakeCase` (KitchenData.swift). Su `Codable` es sintetizado: una propiedad opcional nueva se lee como nula cuando falta en el JSON. No escribas `init(from:)` a mano.
- `KitchenData.updateSettings(draft:ctx:)` y la sobrecarga con parámetros sueltos (`name:currency:defaultMarginPercent:priceStaleDays:timezone:ctx:`) en SettingsRules.swift: un parámetro nulo significa "no cambiar". Las llamadas existentes en `BusinessSettingsView.save()` y en `Features/Onboarding/BusinessSetupView.swift` deben seguir compilando sin tocarlas (BusinessSetupView está fuera de alcance).
- `FrozenBackupTests` y sus fixtures congelados no se tocan y deben seguir pasando.
- El nombre de la cuenta Aye sigue saliendo en la sección "Tu cuenta" de SettingsView como hoy.

**Requisitos:**
1. `KitchenSettings` gana `ownerName: String?` (en JSON `owner_name`), nulo por defecto. Agrega el parámetro al `init` público con valor por defecto nulo, al final, para no romper llamadas existentes.
2. `SettingsUpdateDraft` y la sobrecarga de `updateSettings` con parámetros sueltos ganan `ownerName: String?` con valor por defecto nulo. Reglas: nulo = no cambiar; texto que, recortado de espacios, queda vacío = borrar (guardar nulo); texto recortado de más de 40 caracteres lanza `DomainError.invalidValue(detail: "Tu nombre no puede tener más de 40 caracteres")`; si no, se guarda recortado.
3. Pruebas nuevas en SettingsAndDashboardTests.swift: guarda un nombre con espacios y queda recortado; texto vacío lo borra; 41 caracteres lanza error; actualizar solo el margen no cambia `ownerName`; un JSON de ajustes sin `owner_name` se lee con `ownerName` nulo, y al codificar un valor sale la llave `owner_name`.
4. `BusinessSettingsView` ("Tu negocio"): nuevo campo **arriba** de "Nombre del negocio", con el mismo estilo exacto que `nameField` (mismo alto mínimo, fondo, borde, foco, error):
   - Título: "Tu nombre".
   - Debajo del campo, en texto pequeño `.inkMuted`: "Así te saludamos en Inicio."
   - Valor inicial: `store.data.settings.ownerName` o vacío.
   - Es opcional: vacío no es error.
   - Un `Field` nuevo en el enum de foco para él.
   - En `save()`, pásalo a `updateSettings` como `ownerName` (el texto tal cual; la regla recorta y borra si está vacío). Si el error de dominio menciona "Tu nombre", muéstralo bajo este campo (sigue el patrón de los demás errores).
5. `HomeView.header`:
   - Saludo: si `LocalStore`/el modelo de Inicio da `settings.ownerName` no vacío, "Hola, <ownerName>"; si no, si `session.me?.firstName` no está vacío, "Hola, <firstName>"; si no hay ninguno, solo "Hola". Lee los ajustes igual que el resto de HomeView lee datos locales (no agregues singletons nuevos; si HomeView ya tiene acceso a `LocalStore` o a su modelo, úsalo y que se actualice al volver de Ajustes).
   - Fecha: hoy usa `.capitalized(with:)`, que pone en mayúscula cada palabra ("Lunes, 7 De Diciembre"). Cámbiala para que solo la primera letra vaya en mayúscula ("Lunes, 7 de diciembre"), con el mismo patrón que ya usa HomeView más abajo para las entregas (primera letra con `uppercased()` + el resto).
6. `docs/backup-format.md`: en la línea de `settings`, agrega `owner_name` al final de la lista, con un comentario corto: opcional, nombre con el que la app saluda en Inicio (I50); nulo = usar el de la cuenta.

**Pruebas que corres:**
- `swift test` dentro de `ios/KitchenKit`: todas pasan (las de antes y las nuevas).
- No corras xcodebuild ni el simulador.

**Criterios de aceptación:**
1. `git status` solo muestra los 6 archivos del alcance.
2. Ambos extremos del cable: campo "Tu nombre" en BusinessSettingsView → `updateSettings(ownerName:)` → `KitchenSettings.ownerName` → saludo en `HomeView.header`.
3. Un archivo guardado por la app anterior (sin `owner_name`) abre igual y saluda con el nombre de la cuenta.
4. La fecha de Inicio dice "Lunes, 7 de diciembre".
5. Cero colores nuevos: solo los de Design que ya usa la pantalla.

Si algo choca con el alcance (una firma, un tipo, una prueba que falla por algo de fuera), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (el usuario tiene un cambio suyo sin commitear en el pbxproj: no lo toques).

### FIN DEL PROMPT PARA GEMINI
