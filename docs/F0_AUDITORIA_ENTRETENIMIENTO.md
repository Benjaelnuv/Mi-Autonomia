# Fase F0 — Auditoría de "Mi tiempo libre" (entretenimiento.dart)

Estado: **aprobada por el dueño (23-11-2026) e implementada (F1)**.

## Implementado en F1
- Pestañas reemplazadas por tres opciones grandes (ícono + palabra, ≥ 56 dp, en columna con letra grande): **Salir**, **En casa** y **Necesito ayuda** (abre `PantallaAuxilioSos`).
- Se quitó "Llamar apoyo" (llamada con un toque). La llamada queda solo en `PantallaAuxilioSos`, en su segundo botón.
- Botón **Escuchar** en cada lugar y en cada juego.
- Textos de interfaz en Lectura Fácil ("Juegos tranquilos, a tu ritmo.").
- El contenido (lugares y juegos) no cambió. Como no viene de Firestore, no hay estados de carga, error o sin conexión que mostrar.
- Pruebas: `test/entretenimiento_test.dart`.

## Qué ofrece hoy
- Pantalla "Tiempo libre y salidas" con 2 pestañas (TabBar):
  - **Salidas seguras**: 5 lugares de Providencia (parques, biblioteca, Costanera, talleres) con Metro cercano, descripción y etiquetas de accesibilidad.
  - **Juegos y casa**: 5 sugerencias (Minecraft creativo, Just Dance, Mario Kart, puzzles, mandalas) con un consejo.
- **Tarjeta SOS "¿Te sientes perdido?"**: abre `PantallaAuxilioSos`, abre pictogramas (`necesito_ayuda`, `seguridad_digital`), muestra un diálogo "Qué hacer" y tiene un botón **"Llamar apoyo"** que llama directo (`tel:`) desde esta pantalla.

## Hallazgos
1. **El contenido no viene de Firestore**: las listas están escritas en el código. El encargo asumía Firestore como fuente. No hay estados de carga, error ni sin conexión porque no hay red.
2. **Llamada directa fuera de la pantalla SOS**: "Llamar apoyo" marca con un toque, mientras que en `PantallaAuxilioSos` la llamada está en un segundo botón. Riesgo de llamada accidental. Propuesta: que "Llamar apoyo" abra `PantallaAuxilioSos` (sin cambiar su lógica).
3. **Carga cognitiva alta**: cada tarjeta tiene nombre, Metro, descripción larga y 3 etiquetas. Muchos textos de más de 20 palabras.
4. **Pestañas**: dos niveles (pestaña + lista larga). Para la persona usuaria, una sola lista de opciones grandes es más simple.
5. **Textos**: algunos no son Lectura Fácil ("estimulan tu creatividad", "conducción asistida"). Marcas comerciales de videojuegos sin explicar.
6. **Tamaños**: un número de paso en 13 sp (corregido en G a 14 sp). Botones con padding fijo y texto de 16 sp, sin cambio a columna con letra grande.
7. **Sin "Escuchar"** en las descripciones de lugares.

## Patrones de otras industrias
| Patrón | Se adopta | Se descarta | Por qué |
|---|---|---|---|
| Planificador visual (ahora y siguiente) | Bloques grandes por momento, poco texto | Temporizadores visuales | Las salidas no tienen hora fija |
| Idiomas (metas pequeñas) | Progreso visible, celebración sin castigo (ya en Fase D) | Rachas que se pierden | Generan ansiedad |
| Bienestar (pantallas calmadas) | Un solo llamado a la acción por tarjeta | Audios guiados nuevos | Sería contenido nuevo no pedido |
| Hábitos (metas acumulativas) | Tono amable | Mascotas virtuales | Feature no pedida |
| Ligas sin descensos | Ya en la Vitrina (Fase D) | Comparar con otras personas | Prohibido por el encargo |
| Transporte (ruta paso a paso) | "Cómo llegar" con el pictograma de la línea (deep link `metro_lX`) | Mapas en vivo | Requiere red y permisos nuevos |
| Banca (metas visuales) | Estado claro con palabra + color | — | — |

## Propuesta F1 (para aprobar)
1. Una sola lista de opciones grandes (ícono + palabra): "Salir", "En casa", "Necesito ayuda".
2. Cada lugar: nombre, una frase corta, botón "Cómo llegar" (abre el pictograma de la línea) y botón "Escuchar".
3. "Llamar apoyo" pasa a abrir `PantallaAuxilioSos`.
4. Filas de botones con `FilaAdaptable` (columna con letra grande).
5. Si en el futuro el contenido viene de Firestore: carga, error y sin conexión con "Intentar de nuevo" y un respaldo local silencioso.

## Otras pantallas con problemas de accesibilidad (sin implementar)
| Prioridad | Pantalla | Problema | Propuesta |
|---|---|---|---|
| Alta | `home.dart` | `IntrinsicHeight` en la fila de tarjetas del Inicio | Fila de alto natural (no se tocó: estructura del Inicio protegida) |
| Media | `health.dart` | Cabecera con texto 24 sp sobre rojo `kRed` (E53935): contraste 4.0:1 con blanco | Rojo más oscuro (B91C1C) |
| Media | `calendar.dart`, `crearrutina.dart` | Botones con alto fijo en algunas filas | `ConstrainedBox(minHeight)` |
| Baja | `entretenimiento.dart` | Ver hallazgos 3–7 | Ver propuesta F1 |
