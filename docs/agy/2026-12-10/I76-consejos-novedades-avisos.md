# I76 · Consejos, primeros pasos, novedades y avisos

Bloque I76 · rama ingles-3.0 · después de auditar I72 a I75.

### PROMPT PARA GEMINI — copiar desde aquí

Lee GEMINI.md y docs/agy/_ingles.md. Objetivo: el resto de los textos visibles queda listo para traducirse. No editas archivos .xcstrings.

Excepción autorizada a la regla de GEMINI.md sobre Core, solo para este bloque.

Alcance cerrado, bajo ios/aye-kitchen/aye-kitchen: todo Core/Tips, Core/WhatsNew (más el archivo nuevo WhatsNew.en.json), Core/Notifications, Core/Support/SupportMail.swift, Core/Support/LocationService.swift, Core/Support/ReviewPrompt.swift, Core/Local, Core/Auth (menos DebugAccount.swift) y Design (menos DesignGallery.swift).

1. KitchenTips: cada Text con literal ya es traducible; revisa los que usen variables. Los textos en español no cambian (los aprobó el usuario).
2. FirstSteps: títulos traducibles; los id no cambian.
3. Novedades: WhatsNewStore carga WhatsNew.en.json cuando KitchenLocale.language es en y, si falta o falla, WhatsNew.json. Crea WhatsNew.en.json traduciendo la entrada 2.2.0 con la misma estructura, versiones e iconos.
4. Notificaciones, mensajes de error de ubicación, de respaldo y de cuenta: traducibles. Los prefijos de ids de notificación no cambian.
5. SupportMail: asunto y cuerpo traducibles; la dirección no cambia.

Criterios de aceptación: reporte de archivos revisados y de textos dejados sin envolver con motivo.

Si algo choca con el alcance (una prueba, un tipo, un archivo que no está en la lista), detente y pregunta; no cambies código fuera del alcance. No compiles la app de iOS. No dejes scripts auxiliares; si creas uno, bórralo. No reviertas cambios que veas en archivos fuera de tu alcance: puede haber otro agente trabajando.

### FIN DEL PROMPT PARA GEMINI
