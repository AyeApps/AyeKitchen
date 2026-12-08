# I54 — Pedir una reseña al guardar la primera receta

Bloque I54, rama main. Corre en paralelo con I53 (alcances disjuntos). Lo ejecuta un subagente Sonnet. No cambia el formato de datos.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: cuando la persona guarda su primera receta, la app pide la valoración de App Store con el aviso nativo de StoreKit, una sola vez en la vida de la instalación.

Archivos permitidos (rutas completas desde la raíz del repo, y nada más):
- ios/aye-kitchen/aye-kitchen/Features/Recipes/RecipeEditorView.swift
- Archivo nuevo: ios/aye-kitchen/aye-kitchen/Core/Support/ReviewPrompt.swift

Puntos de integración ya verificados en el código:
- En RecipeEditorView, el botón privado saveButton llama a model.save() (que devuelve la Recipe guardada), luego onSave, Haptics.success() y dismiss(). El modo del editor (crear o editar) lo conoce el modelo RecipeEditorModel en su propiedad mode, con los casos create y edit(recipeId).
- Las recetas activas se cuentan desde LocalStore.shared.data.recipes; una receta borrada tiene deletedAt distinto de nulo, y las activas son las que no lo tienen.
- Otro agente crea en paralelo Core/Support/SupportMail.swift y AppTheme.swift en la misma carpeta: no los toques ni dependas de ellos.

Requisitos:
1. ReviewPrompt.swift: un tipo pequeño con una clave de UserDefaults ("review.requestedAfterFirstRecipe") y dos funciones: una que dice si toca pedir (solo si la clave aún no está marcada, el guardado fue en modo crear y, tras guardar, hay exactamente una receta activa), y otra que marca la clave. Esto es lo que se puede probar; si el target de pruebas de la app existe, agrega una prueba; si no, no lo crees y anótalo en tu resumen.
2. En saveButton, solo cuando el guardado fue exitoso, en modo crear y toca pedir: marca la clave en ese momento (para que nunca se pida dos veces aunque algo falle) y pide la reseña con la acción requestReview del entorno de SwiftUI (StoreKit), esperando cerca de un segundo y medio después de cerrar el editor para que la persona vea primero su receta guardada. Como el editor se cierra con dismiss, la espera y la llamada deben salir de una tarea que no dependa de la vista que se cierra, usando la acción capturada antes de cerrar. Si al probar a mano no aparece, es normal en desarrollo y en TestFlight: Apple decide cuándo mostrarlo; no inventes alternativas ni un aviso propio.
3. Nunca pidas la reseña en modo edición, ni al guardar borradores, ni con más de una receta, ni si la persona ya tenía recetas antes de esta versión (por eso se exige que haya exactamente una receta activa). No cambies el resto del flujo de guardado: onSave, la vibración y el cierre siguen exactamente igual.
4. No agregues textos visibles ni botones nuevos: el aviso es el nativo del sistema.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, los respaldos congelados, RecipeEditorModel y el resto del editor.

Criterios de aceptación: al guardar la primera receta de una cuenta con cero recetas, tras cerrar el editor se invoca requestReview una sola vez; al guardar la segunda no; editar una receta no lo invoca. swift test de ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
