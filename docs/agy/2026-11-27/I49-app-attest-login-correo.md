Bloque I49 de aye-kitchen (es el "I7" del plan `/Volumes/External Disk Sn-001/03-Docs/Trabajo/AyeApps/AyeApps-movil-sin-Turnstile.md`). Repo: `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen`, rama `main`. Corre en paralelo con A1 de aye-auth (otro repo; el contrato de abajo es el mismo que el de A1). Decisión del usuario (2026-11-27): si el iPhone no puede verificar la app, se le dice "Entra con Apple" (sin WebView de Turnstile). Excepción a `_pantallas-locales.md`: este bloque sí toca `Core/Auth` y `Core/Network`, solo en los archivos que dice el alcance.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I49 de AyeKitchen: entrar y crear cuenta con correo desde el iPhone usando App Attest (iOS).**

**Dónde trabajas.** Solo en el repo `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen`, rama `main`, dentro de `ios/aye-kitchen/aye-kitchen/`. Todas las rutas de abajo son de ese repo. El servidor (aye-auth, en `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-auth`) lo hace otro agente al mismo tiempo: **no lo toques**. Úsalo solo para leer su contrato en `docs/agy/2026-11-27/A1-app-attest-y-arreglos.md`.

**Antes de escribir, lee completos:**
- `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/GEMINI.md`: "Reglas de iOS". No compilas la app ni abres el simulador; revisa tu código a mano. Claude compila y prueba en un iPhone al auditar.
- `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-auth/docs/agy/2026-11-27/A1-app-attest-y-arreglos.md`, sección "Contrato con la app".
- En `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/`:
  - `Core/Network/NetworkService.swift` completo: `register`, `login`, `perform`, `RegisterBody`, `LoginBody` y `TokenResponse`.
  - `Core/Network/APIError.swift` (`ErrorBody`).
  - `Core/Auth/KeychainStore.swift`: cómo guarda en el llavero.
  - `Core/Auth/SessionStore.swift`: `signIn` y `signUp`.
  - `Core/Auth/DebugAccount.swift`.
  - `Core/AppConfig.swift`.
  - `Features/Login/LoginView.swift` y `Features/Login/SignUpView.swift`, sus funciones `submit()`.
- La documentación de Apple de `DCAppAttestService` (framework DeviceCheck): `isSupported`, `generateKey()`, `attestKey(_:clientDataHash:)`, `generateAssertion(_:clientDataHash:)` y `DCError.invalidKey`.

**Alcance cerrado.** Solo estos archivos de `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/`:
- Nuevo: `Core/Auth/AppAttestService.swift`.
- Modificados:
  - `Core/Network/NetworkService.swift`: `register`, `login`, sus cuerpos y dos funciones nuevas para los endpoints de atestación.
  - `Core/Network/APIError.swift`: solo `ErrorBody`.
  - `Features/Login/LoginView.swift` y `Features/Login/SignUpView.swift`: solo el manejo de errores en `submit()`.
- No toques `project.pbxproj`, `aye-kitchen.entitlements`, `KeychainStore.swift`, `SessionStore.swift`, `ios/KitchenKit/` ni nada de `Features/` fuera de Login. Si crees que hace falta una capacidad o un entitlement, detente y pregunta (eso lo hace Claude).

**Lo que ya existe y no cambia:**
- Entrar con Apple.
- La cuenta de prueba de Debug (`DebugAccount`).
- Renovar la sesión, cerrar sesión y borrar la cuenta.
- Los tokens del llavero (`KeychainStore`): **la llave de atestación va en otra entrada del llavero y cerrar sesión no la borra**.

**Requisitos.**

1. **`AppAttestService`** (`Core/Auth/AppAttestService.swift`), un `actor` con `static let shared`. `import DeviceCheck` y `import CryptoKit`.
   - `enum AttestPurpose: String, Sendable { case login, register }`.
   - `struct AttestProof: Sendable` con `keyId: String`, `assertion: String` (base64 estándar) y `challenge: String`.
   - `enum AppAttestError: Error, Sendable` con `.unsupported` y `.failed`.
   - **`func proof(purpose: AttestPurpose, email: String) async throws -> AttestProof?`**:
     - **Sin soporte** (`DCAppAttestService.shared.isSupported` es falso): en el simulador (`#if targetEnvironment(simulator)`) devuelve `nil`, y la petición sale sin atestación (sirve con aye-auth local sin Turnstile). En un iPhone lanza `AppAttestError.unsupported`.
     - **Llave registrada** (`ensureRegisteredKey()`): si hay un `keyId` guardado, lo usa. Si no:
       1. `generateKey()`.
       2. Pide un reto con `purpose` "register_key" (`NetworkService.shared.attestChallenge`).
       3. `attestKey(keyId, clientDataHash: SHA256(reto en UTF-8))`.
       4. Manda `key_id`, la atestación en base64 y el reto (`NetworkService.shared.attestRegister`).
       5. **Solo si el servidor responde bien**, guarda el `keyId` en el llavero.
     - **Aserción:**
       1. Pide un reto con `purpose` = `purpose.rawValue`.
       2. `clientData` = el texto `"<reto>:<login|register>:<correo en minúsculas y sin espacios a los lados>"` en UTF-8.
       3. `generateAssertion(keyId, clientDataHash: SHA256(clientData))`.
       4. Devuelve `AttestProof`.
     - Si `generateAssertion` falla con `DCError.invalidKey` (por ejemplo, después de reinstalar la app), borra el `keyId` guardado y repite **una sola vez** desde la llave. Cualquier otro error de DeviceCheck: `AppAttestError.failed`. Los errores de red pasan tal cual.
   - **`func resetKey()`**: borra el `keyId` guardado. Lo usa `NetworkService` cuando el servidor responde `ATTEST_KEY_UNKNOWN`.
   - **Llavero:** una entrada propia, con servicio `"com.ayeapps.ayekitchen.appattest"`, cuenta `"key-id"` y `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, con el mismo estilo de `SecItem*` que `KeychainStore`. Es una llave de este teléfono, no de la persona: no se borra al cerrar sesión ni con "Borrar mis datos".
   - Comentario de cabecera que explique el flujo en 4 pasos y por qué no se borra.

2. **`NetworkService`**:
   - Dos funciones nuevas, sin autorización (`authorized: false`), contra `AppConfig.authBaseURL`:
     - `attestChallenge(purpose: String) async throws -> String`: `POST /attest/challenge` con `{"purpose"}`; devuelve `challenge`.
     - `attestRegister(keyId: String, attestation: String, challenge: String) async throws`: `POST /attest/register` con `key_id`, `attestation` y `challenge`.

     Los cuerpos y las respuestas van en structs `private nonisolated` como los que ya existen. Las llaves salen en snake_case con `JSONCoding`; revisa que `keyId` se codifique como `key_id`.
   - `RegisterBody` y `LoginBody` ganan `attestKeyId: String?`, `attestAssertion: String?` y `attestChallenge: String?` (salen como `attest_key_id`, `attest_assertion` y `attest_challenge`; nulos no se mandan o van como `null`, cualquiera de los dos sirve).
   - `register(...)` y `login(...)`:
     - Antes de mandar, `let proof = try await AppAttestService.shared.proof(purpose:email:)` y lo ponen en el cuerpo (o nulos si `proof` es `nil`).
     - Si el servidor responde 400 con `code == "ATTEST_KEY_UNKNOWN"`: `await AppAttestService.shared.resetKey()` y repiten **una vez** todo (prueba nueva incluida).
     - La firma pública de `register` y `login` no cambia, así que `SessionStore` no se toca.
   - `#if DEBUG`, cuenta de prueba: si hoy `login` o `SessionStore` salen antes de la red para `DebugAccount`, eso se queda igual. Revisa que la cuenta de prueba no pida atestación.

3. **`ErrorBody`** (`APIError.swift`): hoy lee `code` y `message`. aye-auth casi siempre manda solo `{"detail": "texto"}`, y en errores de validación `detail` es una lista.
   - Escribe un `init(from:)` propio que lea `code` como texto opcional, `message` como texto opcional y `detail` como texto opcional con `try?`. Si `detail` no es texto, se ignora sin fallar.
   - `message` queda en `message ?? detail`.
   - Nada más del archivo cambia.

4. **Pantallas** (solo en `submit()`):
   - **`LoginView`:**
     - El caso `400` deja de decir "Desde el iPhone entra con Apple." y muestra `error.localizedDescription` (el texto del servidor).
     - `401` y `404` se quedan como están.
     - Agrega un `catch let error as AppAttestError`, antes del `catch` general, que muestre "Este iPhone no pudo verificar la app. Entra con Apple." con `Haptics.error()` y la misma animación.
     - Quita el comentario de Cloudflare que ya no aplica.
   - **`SignUpView`:**
     - Quita el caso `400 where ... contains("Turnstile")`. El `400` muestra `error.localizedDescription`.
     - El mismo `catch` de `AppAttestError` con "Este iPhone no pudo verificar la app. Crea tu cuenta con Apple."

5. **Comentarios y previews:** no hay previews nuevos. Explica en comentarios cortos el porqué de cada decisión (simulador, reintento único, llave fuera de la sesión).

**Criterios de aceptación.**
1. `git status` en `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen` solo muestra los 5 archivos del alcance.
2. Ambos extremos de cada cable existen:
   - `LoginView` → `SessionStore.signIn` → `NetworkService.login` → `AppAttestService.proof` → `attestChallenge` / `attestRegister` → cuerpo con `attest_*`.
   - Lo mismo para crear cuenta.
3. El texto de `clientData` y los nombres de los campos son **idénticos** al contrato de A1.
4. Cerrar sesión no borra la llave de atestación. Entrar con Apple no pide atestación.
5. Ningún dato de la persona (correo, contraseña) se escribe en logs.

Si algo choca con el alcance o con el contrato (una firma, un entitlement, un tipo), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otro agente trabaja en aye-auth).

### FIN DEL PROMPT PARA GEMINI
