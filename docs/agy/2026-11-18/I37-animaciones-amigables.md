Bloque I37. Rama `main`. Corre en paralelo con K9, I38 e I39 (I38 es dueño de `IngredientFormView.swift` e I39 de `Features/Recipes/`; I37 no los toca). Pedido del usuario (2026-11-18): "pequeñas animaciones que la hagan sentir más amigable, por ejemplo al hacer login la pantalla cambia al instante". Claude ya dejó hecho: `Design/Motion.swift` (`Motion.screen`, `Motion.content`, `Motion.tap`, `Motion.animation(_:reduceMotion:)`, `.kitchenScreenTransition()` y `Haptics.success()/error()/selection()`), y `App/RootView.swift` ya anima el cambio entre bienvenida, entrar, "Preparando tus datos…", "Tu negocio" y la app (fundido con una escala leve; solo fundido con "Reducir movimiento"). Este bloque pone animaciones pequeñas dentro de las pantallas.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I37 de AyeKitchen: animaciones y vibraciones pequeñas en las pantallas (iOS).** Trabaja en la rama `main`. Sigue `GEMINI.md` (sobre todo la regla de iOS de no compilar), `DESIGN.md` y `docs/agy/_pantallas-locales.md`. Antes de escribir, lee completo `ios/aye-kitchen/aye-kitchen/Design/Motion.swift` (ahí están las únicas duraciones y la vibración que vas a usar) y, de cada archivo del alcance, la parte que vas a tocar.

**Alcance cerrado** (todo dentro de `ios/aye-kitchen/aye-kitchen/Features/`): `Login/LoginView.swift`, `Login/SignUpView.swift`, `Home/HomeView.swift`, `Finance/FinanceView.swift`, `Finance/ExpenseFormView.swift`, `Orders/OrderDetailView.swift`, `Orders/OrderFormView.swift`, `Orders/RecordPaymentSheet.swift`, `Catalog/BrandFormView.swift`, `Customers/CustomerFormView.swift`. Nada más. `IngredientFormView.swift` y todo `Features/Recipes/` los trabajan otros agentes: no los toques. `Design/` y `App/` son de Claude: si te falta algo ahí, detente y pregunta.

**Lo que ya existe y no cambia:** la lógica, los modelos, lo que se guarda y cuándo; textos, colores y orden de las pantallas; la animación de `withAnimation` que ya tiene "Primeros pasos" en `HomeView`. Solo agregas movimiento y vibración.

**Reglas de movimiento (valen para todo el bloque).**
- Usa solo `Motion.content`, `Motion.tap` y `Motion.screen` pasados por `Motion.animation(_:reduceMotion:)`, leyendo `@Environment(\.accessibilityReduceMotion)` en la vista. Nada de duraciones, resortes ni curvas sueltas.
- Con "Reducir movimiento" no hay desplazamientos: usa solo `.opacity` como transición en ese caso.
- No animes lo que la persona escribe, ni listas al cargar, ni el teclado.

**Requisitos.**
1. **Entrar y crear cuenta** (`LoginView`, `SignUpView`): el aviso de error (el `Label` con `exclamationmark.triangle.fill` que sale con `errorMessage`) aparece y se va con una transición de fundido más un desplazamiento corto desde arriba, animado con `Motion.content`; para eso, asigna `errorMessage` dentro de `withAnimation` en los lugares donde hoy se pone o se limpia. Cuando un intento falla y queda un mensaje de error, llama `Haptics.error()` una vez. El botón principal cambia entre su texto y el `ProgressView` de `isWorking` con un fundido (`Motion.tap`), sin que el botón cambie de tamaño.
2. **Montos que cambian**: en `OrderDetailView`, los `Text` de Total, Pagado y Saldo (`totals.totalCents`, `totals.paidCents`, `totals.balanceCents`, en sus tres variantes de acomodo) y en `FinanceView` el neto (`summary.netCents`) y los montos de `cobrasteView` y `gastasteView`: agrega `.contentTransition(.numericText())` y anima el cambio de ese valor con `Motion.tap` (con "Reducir movimiento", sin animación de números). Así, al registrar un pago, el saldo "cuenta" hasta su nuevo valor. Conserva `.monospacedDigit()` y no agregues `lineLimit` ni `minimumScaleFactor`.
3. **Inicio** (`HomeView`): el contador de "Primeros pasos" (`countText`) con `.contentTransition(.numericText())` y animado con `Motion.tap` cuando cambia `completedFirstStepsCount`.
4. **Vibración al guardar con éxito**: en `OrderFormView`, `RecordPaymentSheet`, `BrandFormView`, `CustomerFormView` y `ExpenseFormView`, llama `Haptics.success()` justo antes del `dismiss()` que sigue a un guardado exitoso. Lee bien cada archivo: hay `dismiss()` de "Cancelar" y de "Listo sin cambios"; ahí NO va vibración. Si en algún archivo no está claro cuál es el camino de éxito, detente y pregunta.
5. **Pedido** (`OrderDetailView`): cuando cambia el estado del pedido (el chip de estado), el cambio se anima con `Motion.content` (fundido entre el texto viejo y el nuevo).
6. Previews: no cambian; si alguno deja de tener sentido, dime cuál.

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra archivos del alcance.
2. Ninguna duración ni curva fuera de `Motion`; cada animación nueva respeta "Reducir movimiento".
3. Ninguna vibración en Cancelar ni en caminos de error de guardado (en esos solo `Haptics.error()` si ya muestran un mensaje, y solo en Login y SignUp).
4. Nada cambia de lugar, de texto ni de lógica.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en KitchenKit y en el formulario de ingrediente).

### FIN DEL PROMPT PARA GEMINI
