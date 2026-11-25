# Reconstrucción UI "Director de Diseño Universal" — qué cambió

Rama: `feature/mi-dia` (PR #8). **Código escrito sin compilar**: antes de unir, correr
`flutter pub get`, `flutter analyze`, `flutter test` y `flutter test test/black_box/`.

## Qué se respetó (anclas del prompt)

- Inicio con los 6 bloques de colores (tareas azul, dinero verde, salud rojo, calendario
  amarillo, pictogramas celeste, tiempo libre morado), "¡Tócame para hablar!" y el avatar.
- Sin tocar: chanchito, moneda "AUTONOMÍA", moneda APM/USS, `firebase_options.dart`,
  `google-services.json`, `firestore.rules`, la integración con OpenWeather y los nombres
  nativos `AgendaWidgetProvider`, `SosWidgetProvider` y el canal `itsmylife/sos`.

## Archivos nuevos

| Área | Archivos |
|---|---|
| Sistema de diseño | `lib/core/theme/app_tokens.dart`, `lib/core/theme/app_theme.dart` (`buildTheme` ahora usa `AppTheme`) |
| Pictogramas e íconos SVG propios (44) | `assets/pictograms/*.svg`, `assets/icons/*.svg`, `lib/core/constants/app_assets.dart`, generador `tool/generate_senadis_assets.dart` |
| Voz | `lib/services/voz/tts_service.dart`, `speech_text_normalizer.dart`, `stt_service.dart` |
| Pedir ayuda | `lib/services/sos/sos_hardware_service.dart` (tel 133, SMS, brillo máximo) |
| Widgets Android | `lib/services/android_widget_sync_service.dart` (fachada de `AgendaWidgetService`) |
| Componentes base | `lib/shared/base/`: `NoSplitText`, `ResponsiveButtonPair`, `SafeScaffoldWithFab`, `DebouncedButton`, `SpeakableCard`, `OfflineStatusBanner` |
| Pruebas de caja negra | `test/black_box/layout_zero_overflow_test.dart`, `user_journeys_black_box_test.dart`, `soporte_caja_negra.dart` |

## Cambios de comportamiento

- **PIN:** ya no existe "1234" por defecto. Sin PIN propio no hay bloqueo y no se puede
  activar hasta crearlo.
- **Letra:** 3 niveles en Ajustes (Normal 1,0 · Grande 1,35 · Muy grande 1,75), multiplicados
  por la letra del teléfono, con tope de 2,0×.
- **Agua:** se quitaron "2 a 3 litros" y "Máximo 3 L". La meta de vasos la elige la persona en
  Ajustes (0 = solo contar).
- **Voz:** una sola voz para toda la app (es-CL → es-419 → es-ES), con velocidad elegible
  en Ajustes y texto normalizado (sin emojis; "$90.000" → "90 mil pesos"; "L4A" → "Línea 4 A").
  El micrófono espera 5 s de silencio y escucha hasta 30 s.
- **Asistente:** pide permiso antes de usar internet (Ley 21.719) y tiene un modo manual sin
  internet. Se quitó "gatito"; el campo dice "Escribe tu pregunta aquí" y el botón
  "Hablar por voz".
- **Logros:** 3 niveles (Primeros pasos, Buena racha, Hábito logrado) en vez de 5 metales.
- **Pedir ayuda:** brillo al máximo, llamada (persona de confianza o 133), mensaje SMS con
  texto listo y voz. Los widgets de escritorio tienen letra más grande y colores AA/AAA.
- **Textos:** "Venta o changa" → "Venta o trabajo extra"; letra mínima de 16 en toda la app.

## Pantallas

- **Rehechas:** Inicio, Pedir ayuda, Ajustes (letra, voz, agua, internet del asistente).
- **Ajustadas:** Bloqueo (teclado que cabe en 320 dp), Registro (opciones que se apilan),
  Asistente, Mi salud (vaso con antirrebote), Logros, y la letra mínima en todas.
- **Sin rehacer:** Tareas, Dinero, Calendario, Ciclo, Rutinas, Tiempo libre, Perfil y
  Presentación. Usan el tema nuevo; las pruebas de caja negra van a mostrar si alguna se
  desborda en 320 dp o con letra 2,0×.
