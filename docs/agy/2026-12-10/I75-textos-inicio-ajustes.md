# I75 · Textos de Inicio, Finanzas, Ajustes y entrada

Bloque I75 · rama ingles-3.0 · después de auditar I71. En paralelo con los otros bloques de pantallas y K18 (carpetas separadas).

### PROMPT PARA GEMINI — copiar desde aquí

Lee GEMINI.md y docs/agy/_ingles.md. Objetivo: todos los textos visibles de estas pantallas quedan listos para traducirse. En español no cambia nada. No escribes traducciones y no editas ningún archivo .xcstrings (eso es el bloque I77).

Alcance cerrado, bajo ios/aye-kitchen/aye-kitchen: Features/Home, Features/Finance, Features/Settings, Features/Login, Features/Onboarding, Features/Backup, Features/Shared, Features/ComingSoonSheet.swift y la carpeta App.

Ya existe: KitchenLocale (K17), KitchenUnit.displayName y displayAbbreviation, BaseUnit.symbol (K17); formatos Money, Quantity y UnitName ya localizados (I71).

1. Aplica las reglas "Cómo hacer traducible un texto" de docs/agy/_ingles.md a cada archivo del alcance, uno por uno, incluidos los modelos (mensajes de error, subtítulos, resúmenes) y las etiquetas de accesibilidad.
2. Reemplaza todo uso visible de baseUnit.rawValue por baseUnit.symbol, y de unit.name o unit.abbreviation por displayName o displayAbbreviation. Los usos que no se muestran (comparar, guardar, buscar) no se tocan.
3. En FinanceModel los rawValue "Mes" y "Recetas" se muestran: agrega una propiedad title. El enlace de privacidad de SettingsView apunta a https://ayeapps.com/en/kitchen/privacy cuando KitchenLocale.language es en, y se queda como hoy en español.
4. No cambies diseño, lógica ni nombres de funciones.

Criterios de aceptación: en tu reporte, la lista de archivos revisados (todos los del alcance), y los textos que dejaste sin envolver con su motivo.

Si algo choca con el alcance (una prueba, un tipo, un archivo que no está en la lista), detente y pregunta; no cambies código fuera del alcance. No compiles la app de iOS. No dejes scripts auxiliares; si creas uno, bórralo. No reviertas cambios que veas en archivos fuera de tu alcance: puede haber otro agente trabajando.

### FIN DEL PROMPT PARA GEMINI
