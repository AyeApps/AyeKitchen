# Spec reutilizable: CHANGELOG.md

Para llevar un registro de cambios por versión en cualquier proyecto.

## 1. El archivo

- Se llama `CHANGELOG.md` y vive en la raíz del repositorio.
- La versión más nueva va arriba.
- Se escribe para que lo entienda alguien que usa la app, no quien la programa.

## 2. Estructura

1. Título "Cambios por versión" y una o dos líneas que digan qué se anota ahí.
2. Un encabezado de segundo nivel por versión: número y fecha en formato AAAA-MM-DD. La que todavía no sale dice "(en preparación)" en lugar de fecha.
3. Dentro de una versión grande, subtítulos por área de la app (Inventario, Pedidos, Ajustes…) y "Correcciones" al final.
4. Una versión pequeña es solo una lista, sin subtítulos.

Ejemplo de forma:

> ## 1.3.0 (en preparación)
>
> ### Pagos
> - Puedes registrar abonos y ver cuánto falta por cobrar.
>
> ### Correcciones
> - Un doble toque ya no guarda dos veces.
>
> ## 1.2.1 (2026-03-04)
>
> - El texto se lee bien en modo oscuro.

## 3. Cómo escribir cada línea

- Una línea por cambio que la persona pueda notar.
- Di qué puede hacer ahora o qué dejó de fallar: "Puedes buscar por nombre", no "Se agregó SearchViewModel".
- Sin códigos de bloque, números de commit, nombres de archivo ni de clases.
- Varios commits de una misma función son una sola línea.
- No se anotan refactors, pruebas, documentación interna ni cambios que nadie ve.
- Lo que está programado pero apagado se dice así: "Preparado pero apagado".

## 4. Cuándo se actualiza

- Al terminar y revisar cada bloque de trabajo, en la versión en preparación, y en el mismo commit o justo después.
- Al publicar: se cambia "(en preparación)" por la fecha.
- Con el primer cambio posterior se abre la sección de la versión siguiente.
- Las versiones publicadas no se reescriben, salvo para corregir un error.

## 5. Qué número de versión usar

Tres números, `mayor.menor.parche`:

- **Mayor:** cambia la forma de usar la app o algo importante por dentro que la persona nota.
- **Menor:** funciones nuevas.
- **Parche:** solo correcciones y detalles.

## 6. Reconstruirlo en un proyecto que ya existe

1. Busca en el historial de git los commits donde cambió el número de versión; esos marcan los cortes.
2. Junta los commits entre corte y corte. Revisa dónde caen los que se hicieron justo antes o después de subir el número: a veces el número se sube a media versión.
3. Quédate con lo que la persona nota, agrúpalo por área y reescríbelo en lenguaje sencillo.
4. Si no hay certeza de que una versión se publicó, no lo afirmes.

## 7. Relación con la hoja de Novedades

Son dos cosas distintas:

| | `CHANGELOG.md` | Novedades dentro de la app |
| --- | --- | --- |
| Para quién | El equipo | La persona que usa la app |
| Qué lleva | Todos los cambios visibles | Solo lo más importante, de 3 a 9 puntos |
| Cuándo se escribe | Conforme se avanza | Antes de publicar, a partir del changelog |

También sirve de base para el texto "Qué hay de nuevo" de la tienda de apps.

## 8. Regla para el agente de código

Agrega esto, en palabras, al `CLAUDE.md` (o `AGENTS.md`) del proyecto:

> Registro de cambios: tras revisar cada bloque, anótalo en `CHANGELOG.md`, en la versión en preparación y en palabras del usuario, y commitéalo con el bloque.

## 9. Lista de aceptación

- [ ] `CHANGELOG.md` está en la raíz.
- [ ] La versión más nueva está arriba, con fecha o "(en preparación)".
- [ ] Cada línea se entiende sin saber programar.
- [ ] El número de la versión en preparación coincide con el del proyecto.
- [ ] La regla está en las instrucciones del agente.
