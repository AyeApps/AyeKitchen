# Recorrido de prueba 2.2.0 (iPhone, datos reales o de ejemplo)

Hecho el 2026-12-08. Nada de esto se ha visto todavía en pantalla: solo compila y las reglas tienen pruebas (`swift test`, 211). Marca cada paso; si algo se ve raro, anota el número del paso, qué esperabas y qué viste (una captura ayuda). Prueba en claro y en oscuro, y al final con letra grande (Ajustes del iPhone, Tamaño de texto).

Preparación: usa una cuenta con al menos 1 ingrediente con 2 marcas guardadas (por ejemplo harina o leche) y 2 recetas que usen ese ingrediente con marcas distintas fijadas. Haz un respaldo antes (Ajustes, Respaldo) por si quieres volver.

## A. Ajustes (I53, I54)
1. Ajustes > Apariencia: cambia Sistema, Claro, Oscuro. Esperado: toda la pantalla, también el fondo de atrás, cambia junta y suave (sin que la hoja cambie primero).
2. Ajustes > Ayuda > Contactar soporte. Esperado: abre Mail a soporte@ayeapps.com con el bloque de diagnóstico (versión, iOS, modelo, conteos). Sin Mail configurado: alerta con "Copiar dirección".
3. Ajustes > Ayuda > Política de privacidad. Esperado: abre la página en Safari (antes de publicar la web verás la versión vieja sin "Ubicación").
4. Reseña: con una cuenta sin recetas, guarda la primera receta. Esperado: 1.5 s después de cerrar el editor puede salir el aviso de valoración (en TestFlight o desarrollo Apple decide; es normal que no salga).

## B. Tiendas y puestos (I56)
5. Catálogo > Tiendas (Ajustes > Tus tiendas). Crea un Puesto con zona "Mercado de la Cruz" y notas. Esperado: aparece con icono de puesto y la zona debajo del nombre.
6. Edítalo y toca "Usar mi ubicación" estando en un lugar real. Esperado: pide permiso al usar la app, guarda el punto, muestra mapa pequeño, "Abrir en Mapas" y "Quitar ubicación". Niega el permiso en otra tienda: debe poder guardarse sin ubicación y ofrecer "Abrir Ajustes".
7. Abre una tienda que ya tenías sin tipo y guarda sin tocar el tipo. Esperado: sigue sin tipo (no se vuelve Tienda por sí sola).

## C. Compré y marcas (I55, I57)
8. Ingrediente > Compré, modo "A granel": cantidad, unidad, sin marca, y elige tienda o puesto. Esperado: guarda y el historial muestra "Compra" con la tienda en el subtítulo.
9. Compré > A granel > marca > "Nueva marca…". Esperado: abre el formulario de marca; al guardar queda elegida y la compra se guarda con esa marca.
10. Compré > Por paquetes con una marca guardada: 2 paquetes. Esperado: suma 2 veces el tamaño del paquete.

## D. Descontar un pedido (I59, I63)
11. Pedido nuevo con las 2 recetas (marcas distintas del mismo ingrediente). Abre el pedido: Esperado, la tarjeta "Estado del pedido" con 3 pasos y el actual resaltado; en la lista, pastilla grande con icono y franja de color.
12. Toca "En proceso". Esperado: hoja "Descontar del inventario" con una fila por receta y su marca. Cambia una a "A granel o sin marca" y confirma. Esperado: el inventario baja lo mismo que antes y el estado pasa a En proceso.
13. Prueba también "Solo cambiar el estado" (otro pedido) y el menú "Descontar ingredientes".
14. Entregado sin descontar: en otro pedido pendiente, pásalo directo a Entregado. Anota si la app pregunta algo sobre el inventario (esto decide un ajuste pendiente).

## E. Ingrediente: por fuente, uso y gráfica (I60, I64)
15. Detalle del ingrediente: bloque "Por fuente" (cada marca y a granel) y la suma igual a "Tienes X". Con datos viejos puede decir "aprox.".
16. "Uso y niveles": gráfica con el selector Día, Semana y Mes. Esperado: arriba líneas de nivel, abajo columnas de uso con los mismos colores, alineadas. Toca un periodo: se marca en los dos paneles y la tarjeta muestra cifras. "Ver como tabla" muestra los mismos números. Fíjate si en Mes las columnas se ven desiguales.
17. Debajo de la gráfica, el historial por receta y por marca con el detalle de usos.

## F. Contar y ajustes (I52, I58, I61, I62, I65)
18. Ingrediente > Contar. Esperado: una fila por a granel y por cada marca, con "Deberías tener X". Si hay un pedido en proceso que usa el ingrediente, tarjeta "Pedidos en proceso usan este ingrediente" con "ya descontado" o "aún no descontado".
19. En una marca escribe 2 en Paquetes y 200 en Más suelto. Esperado: resumen "2 paquetes de N g + 200 g = ..." y la diferencia con signo.
20. Deja una fila vacía. Esperado: "se queda igual". Si el total difiere, aparece "¿De dónde sale la diferencia?": explica una parte (por ejemplo "Me sobró" de una marca) y guarda.
21. Historial del ingrediente: el conteo muestra "Contado · marca · cantidad" y los orígenes. Un descuento de pedido muestra sus recetas y la marca.
22. Ajustes: elige Merma de una marca y guarda; luego un Ajuste "Sobró". Esperado: "Después tendrías X" coincide con el resultado y el historial muestra la marca.

## Qué reportarme
- Lo que no se vea o no funcione, con el número de paso.
- Textos confusos o botones difíciles de encontrar.
- Cualquier cifra que no cuadre (por ejemplo, la suma de "Por fuente" distinta de "Tienes X").
