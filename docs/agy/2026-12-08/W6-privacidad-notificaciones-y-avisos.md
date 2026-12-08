# W6 — Aviso de privacidad: notificaciones y avisos dentro de la app

Bloque W6, repo ayeappsweb, rama main. Corre en paralelo con K16 (otro repo). Claude ya actualizó el texto fuente en español. El usuario actualiza después App Store Connect.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: actualizar el aviso de privacidad de AyeKitchen publicado en la web (español e inglés) con dos secciones nuevas: "Notificaciones" y "Avisos dentro de la app".

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/ayeappsweb/src/data/kitchenPrivacy.ts
Nada más. Hay archivos modificados en .codebase-memory que no son tuyos: no los toques.

Fuente de verdad del texto en español (solo lectura): /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/docs/app-store/politica-de-privacidad.md. Ya incluye las dos secciones nuevas ("Notificaciones", con dos párrafos, y "Avisos dentro de la app", con uno), colocadas antes de "Menores de edad".

Qué cambiar en kitchenPrivacy.ts, en los dos idiomas:
1. Agrega la sección "Notificaciones" / "Notifications" y la sección "Avisos dentro de la app" / "In-app notices" justo antes de "Menores de edad" / "Minors" y después de la sección de ubicación, con los mismos ayudantes (p, t, b, ul) que usa el archivo. Español: el texto exacto del archivo fuente. Inglés: traducción fiel y natural al inglés de Estados Unidos, sin agregar ni quitar compromisos. Puntos que deben quedar claros en inglés: los recordatorios (entregas, ingredientes faltantes o bajo el mínimo) se programan en el teléfono con datos locales y no pasan por los servidores; la app pide el permiso de notificaciones de iOS y la persona elige cuáles activar; si la persona acepta, por separado, avisos de AyeApps (actualizaciones y avisos importantes) y novedades o promociones, se guarda un token de notificaciones de Apple, un identificador aleatorio de la instalación, la versión de la app y el idioma, solo para enviarlas; no se ligan a la cuenta ni a los datos del negocio; las promociones solo se envían si se aceptan; se pueden apagar en Ajustes o en iOS y al apagarlas se borra el token; al abrir, la app consulta un archivo público con la versión más reciente y los avisos vigentes enviando solo la versión de la app y el idioma; el servidor ve la dirección IP como cualquier sitio y no se usa para identificar ni rastrear.
2. En "Qué datos usamos" / "What data we use" no cambies nada.
3. La fecha de actualización se queda en "8 de diciembre de 2026" / "December 8, 2026".
4. No cambies ninguna otra sección ni la estructura del archivo.

Ya existe y no debe cambiar: src/app/[lang]/kitchen/privacy/page.tsx, sitemap, diccionarios y cualquier otro archivo.

No ejecutes npm run build: Claude compila y verifica tipos al auditar.

Cierre obligatorio: si algo choca con el alcance, detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance.

### FIN DEL PROMPT PARA GEMINI
