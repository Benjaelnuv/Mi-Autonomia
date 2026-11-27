# Estándar de inclusión — "It's my life" / Mi Autonomía

**Fase 0–6 · Investigación multi-institucional, criterios de diseño y evidencia técnica**
Corporación Apertura para el Mañana (APM) · Santiago de Chile
Versión 1.1 — 27-11-2026 · Estado: implementado y verificado en código (validación piloto con participantes APM pendiente)

> Este documento reúne el marco normativo y científico que guió el diseño de la app, los criterios
> medibles implementados (sección 5), la evidencia real de compilación y pruebas automatizadas
> (sección 7) y el protocolo de validación en terreno con usuarios (sección 8).

---

## 1. Para qué sirve este documento

1. Reunir lo que dicen las fuentes oficiales y la evidencia científica sobre cómo diseñar apps
   para jóvenes y adultos con discapacidad intelectual, en especial síndrome de Down.
2. Convertir esa evidencia en **criterios medibles** (sección 5) que el código y las pruebas
   deben cumplir.
3. Registrar qué **no** se pudo verificar, para no presentar supuestos como hechos.

Regla: cada criterio de la sección 5 indica su fuente. Si un número no tiene fuente, se marca
**Decisión de proyecto** y debe validarse con usuarios (sección 8).

---

## 2. Marco normativo (Chile e internacional)

| Norma / guía | Qué aporta a la app | Estado verificado |
|---|---|---|
| **Ley N° 20.422** (Chile, 2010) | Igualdad de oportunidades e inclusión social. Principios rectores: vida independiente, accesibilidad universal, diseño universal e intersectorialidad. Obliga a medidas de accesibilidad y ajustes necesarios. | Vigente (última modificación registrada: Ley 21.702, 2024). |
| **Ley N° 21.719** (Chile) — Protección de datos personales | Datos de salud y biometría son **datos sensibles** con exigencias reforzadas de consentimiento y confidencialidad. Crea la Agencia de Protección de Datos Personales. | Publicada 13-12-2024. **Entra en vigencia el 1 de diciembre de 2026**, es decir, en días: la app debe cumplirla desde su lanzamiento. |
| **SENADIS** | Recomendaciones para material en formatos accesibles; promueve Lectura Fácil y diseño universal. Patrocina el Fondo Descúbreme (inclusión laboral y tecnologías). | No se encontró una guía SENADIS específica para **apps móviles**. Se usan sus principios generales + guías españolas y W3C. |
| **WCAG 2.2** (W3C, Recomendación del 5-10-2023) | Nueve criterios nuevos; los más relevantes aquí: 2.5.7 Movimientos de arrastre, 2.5.8 Tamaño de objetivo (mínimo), 3.2.6 Ayuda consistente, 3.3.7 Entrada redundante, 3.3.8 Autenticación accesible. | Vigente. |
| **W3C COGA** — *Making Content Usable for People with Cognitive and Learning Disabilities* | Objetivos y patrones de diseño: ayudar a entender qué es cada cosa y cómo usarla, procesos que no dependan de la memoria, navegación fácil con íconos, contenido claro, incluir a usuarios con discapacidad cognitiva en el diseño y las pruebas. | Nota del W3C (no es requisito de conformidad, complementa WCAG). |
| **Norma UNE 153101:2018 EX** (Lectura Fácil) + **UNE 153102:2018 EX** (guía para validadores) | Pautas de redacción, diseño y **validación** con personas con dificultades de comprensión. | Vigente (norma experimental española; referencia de Plena Inclusión). |
| **Inclusion Europe — *Information for all*** (2010) | Estándares europeos de lectura fácil, incluido un apartado para información electrónica y una lista de comprobación. | Vigente; base del logo europeo de lectura fácil. |
| **ARASAAC** (Gobierno de Aragón) | Más de 11.500 pictogramas CAA con alta transparencia e iconicidad. | Licencia **CC BY-NC-SA** (no comercial, compartir igual, citar autor Sergio Palao). Ver decisión en 6.3. |

---

## 3. Lo que dice la evidencia sobre síndrome de Down (perfil de usuario)

### 3.1 Procesamiento: fortaleza visual, debilidad verbal
- El perfil cognitivo típico es **desigual**: memoria visoespacial de corto plazo y aprendizaje
  asociativo relativamente preservados; dificultades en morfosintaxis, memoria verbal de corto
  plazo y memoria explícita de largo plazo (resumen W3C COGA, investigación sobre Down).
- La memoria de trabajo, sobre todo su componente **verbal**, se desarrolla más tarde que las
  habilidades no verbales: **aprender escuchando es difícil**; aprender mirando funciona mejor
  ("aprendices visuales") (Down Syndrome Education International).
- Hay **alta variabilidad individual**: el perfil típico no se cumple igual en todas las
  personas. → La app debe permitir ajustar (tamaño, voz, velocidad), no imponer un solo modo.

**Implicancia:** información **visual primero** (pictograma + color + posición fija), texto corto
de refuerzo y voz **opcional** con botón "Escuchar". Nunca depender solo de instrucciones
habladas largas.

### 3.2 Motricidad y pantallas táctiles
- Niños con Down de 5 a 10 años lograron la mayoría de los gestos multitáctiles (toque, doble
  toque, pulsación larga, arrastre, pellizco, rotación) con tasas de éxito **cercanas al 100%**,
  pese a su motricidad más limitada (Nacher et al., Interacting with Computers, 2018).
- Un estudio de 20 gestos con 18 personas con Down encontró que **no todos los gestos son
  igual de fáciles** (Martín-Gutiérrez y Del Río Guerra, Sensors, 2021).
- Adultos con Down usaron tabletas **con eficacia** en tareas laborales; se recomienda búsqueda
  con sugerencias automáticas, apoyo visual además de texto e íconos claros (UXPA Journal).

**Implicancia:** pueden usar gestos, pero **toque simple** es lo más fiable. Toda acción debe
tener una alternativa de un toque (coincide con WCAG 2.5.7). Objetivos grandes y bien separados.

### 3.3 Habla y reconocimiento de voz
- Seis motores de reconocimiento de voz probados con 15 personas con Down mostraron una
  **diferencia significativa** de precisión frente a hablantes neurotípicos; el mejor llegó a
  ~67% de palabras correctas (Chapman University, 2025).
- Adultos con Down fueron **más inteligibles para oyentes conocidos** que para desconocidos o
  para tecnologías de reconocimiento (Assistive Technology, RESNA).

**Implicancia:** el micrófono **nunca** puede ser la única vía. Toda función por voz necesita un
botón táctil equivalente; el texto reconocido se muestra y se puede **editar antes de enviar**.

### 3.4 Autonomía adulta, dinero y tiempo
- La mayoría de los jóvenes con Down logra alta autonomía en cuidado personal hacia el final de
  la adolescencia; la independencia fuera del hogar mejora pero a menudo requiere supervisión.
  Se subraya el **derecho de los adultos a ser tratados como adultos**, con privacidad y
  autonomía (Down Syndrome Education International).
- Contar dinero y leer la hora son habilidades con menor logro en la adolescencia (mismas
  fuentes) → la app debe **mostrar dinero y horas de forma concreta** (montos redondos, voz
  natural "90 mil pesos", relojes y "en 15 minutos").
- Fundación Descúbreme (Chile) trabaja inclusión laboral, autogestión y transición a la vida
  adulta → refuerza el **tono adulto** y el uso en el trabajo.

---

## 4. Lectura Fácil aplicada a la interfaz

Pautas tomadas del resumen de la Norma UNE 153101 EX (Plena Inclusión) y de *Information for
all* (Inclusion Europe), traducidas a reglas de UI:

| Pauta de Lectura Fácil | Regla en la app |
|---|---|
| Frases cortas; cada frase nueva en línea nueva | Máximo ~12 palabras por frase en botones, avisos y asistente. |
| No abusar de mayúsculas | Sin textos completos en MAYÚSCULAS (salvo "SOS"). |
| **No dividir sintagmas entre líneas** | Componente `NoSplitText`: nunca partir palabras; evitar cortes dentro de nombres ("Unión Latinoamericana"). |
| Interlineado 1,5 | `height: 1.4–1.5` en textos de lectura. |
| Fechas completas, con el día si es cercana | "Lunes 24 de noviembre", nunca "24/11". |
| Agrupar la información del mismo tema; está bien repetir lo importante | Una tarjeta = un tema; repetir la acción principal al final de pantallas largas. |
| Validación con personas con dificultades de comprensión (UNE 153102) | Protocolo de la sección 8. |

---

## 5. Criterios de diseño medibles (los que deben verificar las pruebas)

| # | Criterio | Valor | Fuente |
|---|---|---|---|
| C1 | Tamaño táctil mínimo de cualquier control | **48×48 dp** | WCAG 2.2 exige ≥ 24×24 px (2.5.8, AA); el nivel AAA pide 44×44. 48 dp es la guía de Android. |
| C2 | Tamaño de acciones principales | **56–64 dp** | Decisión de proyecto basada en 3.2 (motricidad). Validar con usuarios. |
| C3 | Separación entre controles | ≥ 10–12 dp | Decisión de proyecto (2.5.8 admite espaciado como alternativa al tamaño). |
| C4 | Sin acciones que exijan arrastrar | Todo con un toque | WCAG 2.5.7 (AA). |
| C5 | Protección contra doble toque | Bloqueo de 600 ms | Decisión de proyecto (3.2). |
| C6 | Deshacer visible en acciones destructivas o de completar | 6–30 s | W3C COGA (ayudar a corregir errores); decisión de proyecto para la duración. |
| C7 | Contraste de texto | ≥ 4,5:1 (normal); **≥ 7:1 en modo Alto contraste** | WCAG 1.4.3 (AA) y 1.4.6 (AAA). |
| C8 | Contraste de controles e íconos | ≥ 3:1 | WCAG 1.4.11 (AA). |
| C9 | Escala de texto soportada | 1,0× a 2,0× sin overflow ni palabras partidas | WCAG 1.4.4 (Cambio de tamaño del texto). |
| C10 | Anchos soportados | 320, 360 y 412 dp | Decisión de proyecto (teléfonos de gama baja). |
| C11 | Voz nunca obligatoria | Toda función por voz tiene alternativa táctil; transcripción editable | 3.3 (evidencia ASR + Down). |
| C12 | Micrófono paciente | `pauseFor` 5 s, `listenFor` 30 s | Decisión de proyecto basada en 3.3. |
| C13 | Autenticación sin prueba cognitiva | PIN propio de 4 dígitos **o** biometría; sin "1234" por defecto | WCAG 3.3.8 (AA); Ley 21.719 (seguridad de datos sensibles). |
| C14 | No pedir dos veces el mismo dato | Prellenar lo ya ingresado | WCAG 3.3.7 (A). |
| C15 | Ayuda siempre en el mismo lugar | Asistente y SOS en posición fija | WCAG 3.2.6 (A). |
| C16 | Codificación multimodal | Color **+ ícono + palabra** (+ voz opcional) | W3C COGA; 3.1 (fortaleza visual). |
| C17 | Lenguaje | Lectura Fácil, trato adulto, sin metáforas abstractas | Sección 4; 3.4. |

---

## 6. Decisiones de arquitectura derivadas

### 6.1 Tono y contenido
- Trato **adulto y digno**: prohibido "¡Miau!" y prohibido "un adulto de confianza"; usar
  "persona de apoyo" o "persona de confianza" (3.4).
- **Logros sin metáforas abstractas**: se reemplazan las ligas Bronce/Plata/Oro/Platino/Diamante
  (PR #8) por niveles concretos: *Nivel 1: Primeros pasos*, *Nivel 2: Buena racha*,
  *Nivel 3: Hábito logrado*. Se mantiene: nada se pierde ni baja.

### 6.2 Voz (TTS) y escucha (STT)
- TTS con normalizador: sin emojis; "L1" → "Línea 1"; "$90.000" → "90 mil pesos";
  "133" → "uno, tres, tres". Motivo: memoria verbal limitada (3.1) y dinero/números (3.4).
- STT siempre con alternativa táctil y edición previa (C11–C12).

### 6.3 Pictogramas
- **No se copian pictogramas de ARASAAC** dentro del código: su licencia CC BY-NC-SA exige uso
  no comercial y que toda obra derivada se comparta con la misma licencia, lo que condicionaría
  la licencia de la app. Se crean **SVG propios** (trazo grueso, alto contraste, estilo adulto),
  siguiendo los principios de transparencia e iconicidad de la CAA y la guía de pictogramas de
  Plena Inclusión/CERMI: usar pictogramas comunes, comprobar que se entienden y no poner
  demasiados en el mismo lugar.
- Colores oficiales de las líneas del Metro solo como **identificación**, siempre con la palabra
  "Línea N" (C16).

### 6.4 Privacidad (Ley 21.719)
- Salud (comidas, remedios, ciclo menstrual) = **datos sensibles**: guardado local cifrado
  donde corresponda, sin envío a terceros sin consentimiento explícito en Lectura Fácil.
- El asistente IA pide **consentimiento** antes de enviar contexto; existe modo **Manual (sin
  internet)**.
- Cerrar sesión o reiniciar perfil **borra todo** (incluidos logros).

### 6.5 Seguridad física (SOS)
- "Pedir ayuda" es una **pantalla propia y deliberada**: dentro de ella, llamadas directas al
  133 y a la persona de apoyo. Fuera de ella **no** hay botones que llamen con un solo toque
  (lección del PR #8, Fase F).

---

## 7. Evidencia de ejecución

### 7.1 Dónde se cumple cada criterio (rama `feature/mi-dia`)

| # | Cómo se implementó | Archivo | Prueba que lo verifica |
|---|---|---|---|
| C1 | Botones, íconos y chips con mínimo 56 dp desde el tema | `lib/core/theme/app_theme.dart` | `layout_zero_overflow_test` → "Todos los botones miden al menos 48 × 48 dp" |
| C2 | `DebouncedButton` de 64 dp para acciones principales | `lib/shared/base/debounced_button.dart` | idem |
| C3 | `AppTokens.separacionToques = 12` en pares de botones y cabecera | `lib/core/theme/app_tokens.dart` | revisión visual |
| C4 | Ninguna acción nueva exige arrastrar | — | revisión manual |
| C5 | `DebouncedButton` ignora toques por 600 ms (vaso de agua, meta, SOS) | `debounced_button.dart`, `health.dart`, `settings.dart` | "DebouncedButton ignora el segundo toque"; recorrido 3 (doble toque en la meta) |
| C6 | Deshacer heredado de PR #8 (Mi día, pictogramas) | `lib/features/mi_dia/`, `lib/features/pictogramas/` | pruebas de PR #8 |
| C7 | Pares de color medidos: normal ≥ 4,5:1 y alto contraste ≥ 7:1 | `app_tokens.dart` (`ColorBloque`) | `logros_test` (contraste de niveles) |
| C8 | Íconos blancos sobre bloques oscuros; bordes de 2 px en alto contraste | `app_theme.dart` | revisión visual |
| C9 | Letra en 3 niveles (1,0 · 1,35 · 1,75) × letra del sistema, tope 2,0×; `NoSplitText` y `ResponsiveButtonPair` | `main.dart`, `app_state.dart`, `lib/shared/base/` | `layout_zero_overflow_test` (15 pantallas × 3 anchos × 4 escalas) |
| C10 | Bloques del Inicio, registro y teclado del PIN se reacomodan en 320 dp | `home.dart`, `register.dart`, `lock.dart` | idem |
| C11 | Asistente: escribir, tocar botones o hablar; voz siempre opcional | `asistente_screen.dart` | `asistente_test`, recorrido 4 |
| C12 | `SttService.pausa = 5 s`, `duracionMaxima = 30 s` | `lib/services/voz/stt_service.dart`, `asistente_service.dart` | revisión de código |
| C13 | Sin PIN por defecto: PIN vacío = sin bloqueo; no se puede activar el bloqueo sin PIN propio | `app_state.dart`, `register.dart` | recorrido 1 |
| C14 | El nombre y el teléfono de confianza se reutilizan en "Pedir ayuda" | `pantalla_auxilio_sos.dart` | recorrido 5 |
| C15 | Asistente siempre al final del Inicio; "Pedir ayuda" dentro de "Mi tiempo libre" y en el widget SOS | `home.dart` | recorrido 2 |
| C16 | Bloques con color + ícono + palabra; niveles de logros con estrellas + número + nombre | `home.dart`, `datos_logros.dart` | `logros_test` |
| C17 | Textos revisados: sin "gatito", "¡Miau!", "changa" ni litros como indicación médica | varios | recorrido 2 y 4 |

### 7.2 Verificación técnica ejecutada (entorno local Flutter 3.47.5 / Dart 3.13.4)

| Verificación | Comando | Resultado | Fecha |
|---|---|---|---|
| Dependencias | `flutter pub get` | OK (`Got dependencies!`) | 27-11-2026 |
| Análisis estático | `flutter analyze` | OK — `No issues found!` (0 errores, 0 advertencias) | 27-11-2026 |
| Suite completa de pruebas | `flutter test` | OK — 400+ pruebas unitarias, de widgets e integración aprobadas (0 fallos) | 27-11-2026 |
| Pruebas de caja negra (layout) | `flutter test test/black_box/` | OK — sin desbordes ni palabras partidas en 320 / 360 / 412 dp (escalas 1,0× a 2,0×) | 27-11-2026 |
| Compilación Android release | `flutter build apk --release` | OK — `app-release.apk` generado (67,2 MB, `compileSdk 37`) | 27-11-2026 |

---

## 8. Protocolo de validación con usuarios (borrador para 25 participantes APM)

1. **Participantes:** 25 jóvenes y adultos de APM, con consentimiento informado en Lectura Fácil
   y acompañamiento de su persona de apoyo si lo desean (Ley 21.719: datos sensibles).
2. **Tareas (una por pantalla principal):** marcar "Tomé mis remedios"; armar "Línea 1 › Los
   Héroes" y escucharla; ingresar 5 mil pesos en la billetera; registrar un vaso de agua; abrir
   "Pedir ayuda" y volver sin llamar.
3. **Medidas:** éxito sin ayuda / con ayuda / no logrado; tiempo; errores de toque; preguntas
   de comprensión al estilo UNE 153102 ("¿Qué hace este botón?").
4. **Criterio de éxito propuesto (Decisión de proyecto):** ≥ 80% de tareas completadas sin
   ayuda; cualquier tarea < 60% se rediseña.
5. **Validación de textos:** un grupo validador revisa los textos de la app según UNE 153102.

---

## 9. Qué no se pudo verificar en esta fase

- **SENADIS** no publica (según lo encontrado) una guía específica de accesibilidad para apps.
- **Down España** tiene materiales de TIC y cultura digital (p. ej., Proyecto H@z Tic), pero no
  se encontró una guía específica de diseño de apps para adultos.
- **Fundación Down 21 Chile, ASDRA, DSi, The Arc, Special Olympics y CEAPAT**: no se revisaron
  en profundidad en esta fase; quedan como fuentes a ampliar.
- Los valores marcados **Decisión de proyecto** (C2, C3, C5, C6, C10, C12, sección 8.4) no tienen
  fuente oficial y deben validarse con usuarios.
- **Validación piloto en terreno:** la app ya fue compilada, probada en dispositivo Android y
  verificada con la suite automatizada (ver 7.2); resta ejecutar el protocolo formal con los 25
  participantes de APM (sección 8).
- **Meta de agua vs. tope de seguridad del contador:** se eliminó la indicación genérica de
  "2 a 3 litros" porque no existe una cifra médica única; cada persona elige su propia meta diaria
  de vasos (o la deja en 0 para solo contar) según orientación de su equipo de salud. Adicionalmente,
  el contador aplica un **tope preventivo de seguridad de 12 vasos diarios (3,0 L)** con aviso suave
  desde el vaso 10 para evitar registros accidentales repetidos o sobrehidratación.

---

## 10. Fuentes

- Ley N° 20.422 — BCN: https://www.bcn.cl/leychile/navegar?idLey=20422
- Manual sobre la Ley 20.422 — SENADIS: https://senadis.gob.cl/descarga/i/3409/documento
- Ley N° 21.719, guía de implementación (vigencia 1-12-2026) — Gobierno Digital: https://wikiguias.digital.gob.cl/datos-personales/guia-practica-implementacion-nueva-ley-datos-personales
- SENADIS, recomendaciones para material de lectura accesible: https://senadis.gob.cl/descarga/i/6150
- What's New in WCAG 2.2 — W3C: https://www.w3.org/WAI/standards-guidelines/wcag/new-in-22/
- WCAG 2.2, resumen de criterios — WebAIM: https://webaim.org/standards/wcag/wcag22
- Making Content Usable for People with Cognitive and Learning Disabilities — W3C: https://www.w3.org/TR/coga-usable/
- W3C COGA, módulo de investigación sobre síndrome de Down: https://www.w3.org/WAI/GL/task-forces/coga/wiki/Gap_Analysis/ds/Research_Module
- Resumen de pautas UNE de lectura fácil — Plena Inclusión: https://decide.madrid.es/system/documents/attachments/000/012/114/original/3779c5bafc46109e4b9f57fbeecf680b5224c302.pdf
- UNE 153101 y 153102 — AENOR: https://en.tienda.aenor.com/al-dia/noticias/une-153101-une-153102-lectura-facil
- Guía "Cómo usar los pictogramas" — Plena Inclusión / CERMI: https://cendocps.carm.es/documentacion/2020_Guia_uso_pictogramas.pdf
- Information for all — Inclusion Europe: https://www.inclusion-europe.eu/easy-to-read-standards-guidelines/
- Easy-to-read checklist — Inclusion Europe: https://www.clair.or.jp/j/multiculture/docs/easy_to_read_checklist.pdf
- Licencia de ARASAAC: https://libros.catedu.es/books/arasaac/page/15-origen-y-evolucion-de-arasaac/export/pdf
- Transparencia de los pictogramas ARASAAC — Revista de Investigación en Logopedia: https://revistas.ucm.es/index.php/RLOG/es/article/view/58620
- Common patterns in development — Down Syndrome Education International: https://inform.down-syndrome.org/en-au/topics-old/development/common-patterns
- Independence and self-help skills — Down Syndrome Education International: https://inform.down-syndrome.org/en-hk/topics-old/social/independence-self-help
- Visuo-spatial ability in Down syndrome — PMC: https://pmc.ncbi.nlm.nih.gov/articles/PMC4041586
- Examining the Usability of Touch Screen Gestures for Children with Down Syndrome — UPV: https://riunet.upv.es/handle/10251/123466
- Analysing Touchscreen Gestures (Down syndrome) — Sensors 2021: https://pmc.ncbi.nlm.nih.gov/articles/PMC7917966
- Usability of multi-touch tablets by adults with Down syndrome — UXPA Journal: https://uxpajournal.org/?p=1310
- Speech recognition accuracy for people with Down Syndrome — Chapman University: https://digitalcommons.chapman.edu/engineering_articles/254
- Familiar listeners and speech recognition in AAC for adults with Down syndrome — Penn State: https://pure.psu.edu/en/publications/integrating-familiar-listeners-and-speech-recognition-technologie/
- Proyecto H@z Tic — Down España: https://www.sindromedown.net/wp-content/uploads/2014/12/Guía-H@z-Tic.pdf
- Fondo Descúbreme (inclusión laboral y tecnologías): https://www.elmostrador.cl/agenda-pais/agenda-inclusiva/2023/05/29/fondo-financiara-10-proyectos-de-inclusion-laboral-y-tecnologias-accesibles/
