# W4 — Aviso de privacidad de AyeKitchen: ubicación de tiendas y puestos

Bloque W4, repo ayeappsweb (no aye-kitchen), rama main. Corre en paralelo con K11 (otro repo). Claude ya actualizó el texto fuente en español. El usuario actualiza después App Store Connect (ficha de privacidad).

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: actualizar el aviso de privacidad publicado en https://ayeapps.com/es/kitchen/privacy (y su versión en inglés) porque la próxima versión de la app podrá guardar la ubicación de una tienda o puesto cuando la persona toque un botón.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/ayeappsweb/src/data/kitchenPrivacy.ts

Fuente de verdad del texto en español (solo lectura, no la edites): /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/docs/app-store/politica-de-privacidad.md. Ya incluye los cambios.

Qué cambiar en kitchenPrivacy.ts, en los dos idiomas:
1. La fecha de actualización pasa a "8 de diciembre de 2026" en español y "December 8, 2026" en inglés.
2. En "Qué datos usamos" / "What data we use", en la viñeta de lo que la persona captura en la app, donde dice tiendas, cambia a tiendas y puestos con su zona y, si la persona lo pide, su ubicación en el mapa, con el mismo texto que el archivo fuente. En inglés, traducción fiel: stores and stalls (with their area and, if you ask for it, their location on the map).
3. Nueva sección "Ubicación" / "Location" colocada justo antes de "Menores de edad" / "Minors", con el texto exacto del archivo fuente en español y una traducción fiel y natural al inglés de Estados Unidos, sin agregar ni quitar compromisos (se usa una sola vez al tocar "Usar mi ubicación", no se sigue ni se usa en segundo plano, solo se guarda latitud y longitud de esa tienda o puesto en el teléfono y en el respaldo, no se usa para publicidad ni se comparte, se puede quitar el punto o negar el permiso y seguir usando la app). El botón se llama "Usar mi ubicación" en español y "Use my location" en inglés.
4. No cambies ninguna otra sección ni la estructura del archivo; usa los mismos ayudantes que ya usa el archivo para párrafos, viñetas y negritas.

Ya existe y no debe cambiar: src/app/[lang]/kitchen/privacy/page.tsx, sitemap, diccionarios y cualquier otro archivo. Hay archivos modificados en .codebase-memory que no son tuyos: no los toques.

No ejecutes npm run build: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance, detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance.

### FIN DEL PROMPT PARA GEMINI
