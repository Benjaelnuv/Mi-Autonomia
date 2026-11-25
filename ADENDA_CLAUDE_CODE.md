# Adenda para Claude Code — leer ANTES del prompt de reconstrucción

Estos puntos se verificaron el 23-11-2026 y **tienen prioridad** sobre el prompt cuando choquen.
La Fase 0 ya está hecha: ver `ESTANDAR_INCLUSION_DOWN_SENADIS.md` (no repetirla; ampliarla solo
en lo marcado en su sección 9).

## 1. Ramas del repo (el prompt asume algo que no es así)
- `master` **no tiene la app**: solo `README.md`, `mixins` y `.github/workflows/`
  (`actualizar_clima.yml`, `actualizar_feriados.yml`, que actualizan Firestore por cron).
- La app completa está en `main`. La versión más nueva está en **`feature/mi-dia`**
  (PR #8), que incluye además el PR #7 de Ricardo ("Rework": alarmas, SOS, widgets). Ambos PR
  siguen abiertos.
- **Base de trabajo:** crear `feat/senadis-clean-rebuild` desde `origin/feature/mi-dia`, no
  desde `master`.
- **Entrega en `master`:** antes de mergear, revisar `git merge-base origin/master HEAD`.
  Si las historias no tienen ancestro común, el merge necesita `--allow-unrelated-histories`.
  Conservar los dos workflows de `master` (los cron corren desde la rama por defecto).
  Confirmar con el equipo antes del `git push` a `master`.

## 2. Primero, comprobar que lo existente compila
`feature/mi-dia` nunca se compiló. Antes de reconstruir:
```
flutter pub get && flutter analyze && flutter test
```
y corregir lo que falle. Así la base es confiable.

## 3. Qué reutilizar del PR #8 (ya hecho, solo integrarlo al nuevo diseño)
- `lib/features/asistente/respuesta_asistente.dart` y `cliente_asistente.dart`: validación de
  respuestas, tiempo de espera, reintento, doble toque (40/40 pruebas en DartPad).
- `lib/features/pictogramas/datos_opciones.dart`: estaciones de **todas** las líneas,
  verificadas en metro.cl, **incluidas las extensiones** de L2 (El Bosque, Observatorio, Copa
  Lo Martínez, Hospital El Pino) y L3 (Ferrocarril, Lo Cruzat, Plaza Quilicura). No inventar
  ni quitar estaciones.
- `lib/features/mi_dia/mi_dia_logica.dart`: lógica pura de Mi día (bloques, tarjeta urgente,
  textos de atraso, resumen de voz) con sus pruebas.
- `lib/features/mi_dia/constantes_remedios.dart`: valores PLACEHOLDER (120 min, 3 pospuestas),
  pendientes de validación con un profesional de salud.

## 4. Correcciones al prompt
- **Logros:** el prompt prohíbe ligas abstractas. Reemplazar Bronce/Plata/Oro/Platino/Diamante
  del PR #8 por *Nivel 1: Primeros pasos*, *Nivel 2: Buena racha*, *Nivel 3: Hábito logrado*.
  Mantener que el progreso nunca baja.
- **Pictogramas del Metro:** la lista de SVG del prompt **no incluye la Línea 5**. Agregar
  `metro_l5.svg` (verde).
- **Llamadas SOS:** llamadas directas solo **dentro** de la pantalla "Pedir ayuda". Ningún botón
  fuera de ella llama con un toque (decisión aprobada en la Fase F del PR #8).
- **Ley 21.719:** entra en vigencia el **1 de diciembre de 2026**. Los datos de salud son
  sensibles: consentimiento en Lectura Fácil y purga total al cerrar sesión.
- **WCAG 2.2 2.5.8** exige como mínimo 24×24 px; los 48–64 dp del prompt son más estrictos
  (bien), pero son decisión de proyecto, no requisito WCAG.
- **ARASAAC:** no copiar sus pictogramas (licencia CC BY-NC-SA, obliga a compartir igual).
  Crear SVG propios, como pide el prompt.
- **Tipografía:** con `google_fonts` la fuente se descarga en tiempo de ejecución. Para el
  modo sin internet del Metro, incluir los archivos de la fuente en `assets/` (Atkinson
  Hyperlegible y Lexend tienen licencia OFL) y registrar la licencia.
- **Voz `com.google.android.tts`:** puede no estar instalada en todos los teléfonos. Usar el
  motor por defecto como respaldo y nunca fallar si no hay voz.

## 5. Archivos que no se tocan
`firebase_options.dart`, `google-services.json`, `firestore.rules`, la integración con
OpenWeather y los nombres de `MethodChannel` hacia `AgendaWidgetProvider`,
`SosWidgetProvider` y `MainActivity`.
