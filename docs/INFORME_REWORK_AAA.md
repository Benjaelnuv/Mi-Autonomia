# Rework AAA — "Mi Autonomía" (`itsmylife`)

USS × Agrupación Providencia Down · noviembre 2026

Archivos de esta entrega:
- `Mi_Autonomia_Kirksaso-main_reworkAAA.zip`: proyecto completo, listo para `flutter pub get`.
- `rework_aaa.patch`: diff unificado exacto contra la versión anterior (39 archivos).

---

## 1. Auditoría de integración (8 Reglas de Oro)

| # | Regla | Estado | Dónde se cumple |
|---|-------|--------|-----------------|
| 1 | Trato adulto, sin infantilizar | ✅ | `grep -rniE "tutor\|cuidador\|niño\|adulto a cargo\|adulto responsable"` en `lib/`, `test/` y `android/` no encuentra nada. Se reescribió la instrucción del asistente, que tenía esas palabras literales en su prompt. Solo se usa "persona de confianza" / "monitores de apoyo". |
| 2 | Cero overflows | ✅ | Las pantallas nuevas usan `SingleChildScrollView` + `IntrinsicHeight` + `FittedBox`. El diálogo de PIN de Salud ahora tiene scroll. Las hojas siguen descontando `viewInsets.bottom` (`showSheet`). |
| 3 | Reducir movimiento | ✅ | Resorte, onda de agua, odómetro, confeti, `OpenContainer`, campana de la alarma, splash y moneda pasan a `Duration.zero` y escala `1.0`. Con el ajuste activo el confeti se reemplaza por una insignia quieta. |
| 4 | Seguridad local | ✅ | El PIN sigue en `flutter_secure_storage`. **Corregido:** el diálogo de PIN del ciclo no aplicaba el bloqueo de 60 s tras 5 intentos; ahora sí, y también al entrar a Salud. **Corregido:** a los campos de dinero les faltaba el tope de 9 dígitos en el teclado. `validaciones.dart` queda igual. |
| 5 | Biometría | ✅ | `MainActivity` sigue heredando de `FlutterFragmentActivity` (solo se le agregó el canal `itsmylife/sos`). |
| 6 | Salida segura (RF-15) | ✅ | `PopScope` intacto en `crearrutina.dart` y en las hojas de billetera y deseos. Se agregó también a la hoja "Guardar plata en un deseo", que no lo tenía. |
| 7 | Pictogramas con voz | ✅ | El catálogo no cambió. Se agregaron accesos directos a Transporte (L1, L6, micro y Bip) y a **Seguridad Digital** desde la tarjeta SOS. La franja de texto inferior es más grande (27 sp). |
| 8 | Asistente multimodal | ✅ | Micrófono, botones y `TextField` con ícono de teclado y botón de envío, sin cambios. `Tú: "..."` sigue sobre la respuesta. |

---

## 2. Archivos nuevos (11)

| Archivo | Qué hace |
|---|---|
| `lib/services/alarma_rutinas_service.dart` | Singleton. Usa `exactAllowWhileIdle` y baja a `inexactAllowWhileIdle` si Android no permite alarmas exactas. Programa con `fullScreenIntent`, vibración rítmica y melodía en bucle (`FLAG_INSISTENT`). Postergación de 10 min, ids estables (FNV-1a) y cálculo en Dart puro para los tests. |
| `lib/screens/alarma_emergente_screen.dart` | Reloj gigante, nombre de la rutina, botón verde de 68 px "¡Comenzar mi rutina!" y botón amarillo de 56 px "Recordar en 10 minutos". Incluye `PantallaPasosRutina`, que muestra los pasos en letra grande y lanza confeti al completarlos. |
| `lib/shared/widgets/boton_fisico_spring.dart` | Al presionar: escala 0.94 y `lightImpact`. Al soltar: `easeOutBack` en 180 ms. Área táctil mínima de 48 px. |
| `lib/shared/widgets/barra_agua_ondulante.dart` | `CustomPainter` con `sin(x + t)` y subida con resorte. Escala de 8 a 12 vasos. Al llegar a 2 L se vuelve turquesa/dorado y aparece "¡Meta lograda! 🌟". En alto contraste usa colores sólidos. |
| `lib/shared/widgets/contador_animado.dart` | Odómetro con `TweenAnimationBuilder<double>`. Se usa en la billetera, el total en deseos y los vasos de agua. |
| `lib/shared/widgets/celebracion_logro.dart` | Estrellas y confeti durante 1,5 s en el Overlay raíz, sin bloquear toques. Se dispara en los 3 hitos: meta de agua, rutina completa y deseo alcanzado. |
| `lib/features/pictogramas/pantalla_auxilio_sos.dart` | "Necesito ayuda, por favor / ¿Me puede orientar?" en letra gigante y con voz `es-CL` a 0.42. Botón para llamar a la persona de confianza. Abre **sin PIN**. |
| `android/.../SosWidgetProvider.kt` y sus recursos | Widget 2×2. El botón rojo llama con un toque; el azul abre el auxilio sin PIN. |
| `android/app/src/main/res/raw/alarma_suave.wav` | Melodía suave generada: arpegio do-mi-sol-la de 3,2 s, a volumen moderado. |
| `test/alarma_rutinas_test.dart` | 18 tests. |
| `test/hidratacion_background_test.dart` | 8 tests. |

`lib/screens/intro.dart` ya existía y se **reescribió**. Ahora tiene la moneda girando, los sellos USS × APM y el paso automático a los 2 s.

## 3. Archivos modificados

Los 9 pedidos más los que fueron necesarios para cumplir las reglas (detalle exacto en `rework_aaa.patch`):

- **AndroidManifest.xml:** se agregaron los 6 permisos, `showWhenLocked`, `turnScreenOn`, `CALL_PHONE` y el receptor del widget SOS. **Faltaba `ActionBroadcastReceiver`**: sin él, ningún botón de notificación respondía. También se agregaron las consultas `tel:`, sin las cuales `canLaunchUrl('tel:')` devuelve `false` en Android 11+ y el botón "Llamar apoyo" podía fallar.
- **main.dart:** `@pragma('vm:entry-point') notificationTapBackground`, el enrutamiento de la alarma (en frío y en caliente), el widget SOS y la relectura de los vasos de agua al volver a la app.
- **app_state.dart:**
  - `ahorroYSaludHoy` y `dulcesToday`.
  - **Las rutinas ahora se guardan en el teléfono.** Antes vivían solo en memoria y se perdían al cerrar la app, así que el despertador no podía funcionar.
  - Id estable por rutina, hook `alCambiarRutinas` y `pinSaludHabilitado`.
- **phone_notification_service.dart:** botón accionable de agua, aviso del ciclo a las 08:30 ("Recuerda guardar toallitas en tu mochila 🎒") sin reprogramarlo en cada cambio de estado, y registro del vaso en `SharedPreferences` (Dart puro y testeable).
- **home.dart:** las 4 tarjetas maestras usan `OpenContainer` + `BotonFisicoSpring`, con borde de 2 px en alto contraste.
- **health.dart:**
  - Barra de agua viva y botón "Registrar vaso de agua".
  - PIN opcional para entrar a Salud.
  - `heavyImpact` al elegir algo azucarado.
  - **Corregido:** la tarjeta de alimentación era `const` y no se redibujaba al sumar un vaso.
- **wishlist.dart:** odómetro, confeti al cumplir un deseo, tope de 9 dígitos, encabezado sin degradado en alto contraste y `selectionClick` en las pestañas.
- **entretenimiento.dart:** chips 🔴 L1, 🟣 L6 y 💳 Bip en cada panorama, botones de auxilio y Seguridad Digital, y la moneda de premio (se desbloquea al completar una rutina o todas las tareas).
- **asistente_screen.dart:** saludo proactivo del logro cruzado, que también se lee en voz alta si está activa la lectura automática.
- **Necesarios además:**
  - `theme.dart`: bordes de 2 px en alto contraste.
  - `profile.dart`: interruptor del PIN de Salud y permiso de llamada.
  - `crearrutina.dart`: la alarma reemplaza la notificación simple, para que no suenen dos avisos, y se agregó el confeti.
  - `pantalla_pictogramas.dart`: categoría y pictograma iniciales.
  - `coin_flip_widget.dart`: respeta Reducir movimiento.
  - `agenda_widget_service.dart`: datos del widget SOS.
  - `storage_service.dart`: `reload()`.
  - `MainActivity.kt` y `build.gradle.kts`: `androidx.core`.
  - `pubspec.yaml`: `animations: ^2.0.11`.

## 4. Decisiones que difieren del encargo

- **"Mis ahorros" es verde, no amarillo:** en el código actual la tarjeta amarilla es "Mi calendario". Se mantuvo la paleta semáforo para no romper la lógica de colores.
- **Logos USS/APM:** no hay archivos oficiales en `assets/`. El splash usa los emblemas SVG de la moneda (`svgCaraUSS` / `svgCaraAPM`). Para usar los oficiales, basta con reemplazar `_Sello` por `Image.asset`.
- **Widget SOS:** es un widget aparte (`SosWidgetProvider`), así el de Agenda queda intacto.
  - Si no hay teléfono guardado, abre el marcador con el 133 escrito pero **no llama solo**, para evitar llamadas accidentales.
  - Si Android no dio el permiso de llamada, abre el marcador con el número de la persona de confianza.
- **Pasos de la rutina tras la alarma:** se abren sin PIN, pero solo muestran los pasos de esa rutina.
- **Android 14+:** el permiso de "notificaciones a pantalla completa" puede venir apagado. Sin él, la alarma suena igual pero aparece como aviso flotante. Para activarlo: Ajustes › Apps › It's my life › Notificaciones de pantalla completa. Conviene revisarlo con cada teléfono en la jornada de validación.
- **Play Store:** `USE_EXACT_ALARM` exige justificar que la app tiene función de despertador. Para el APK de la jornada de validación no afecta.

## 5. Comandos de verificación

```bash
flutter pub get          # agrega "animations" a pubspec.lock
flutter analyze --no-pub
flutter test
flutter build apk --debug
```

**Importante:** en el entorno donde se hizo este rework no hay Flutter SDK y no hay acceso a pub.dev, así que **no se pudieron ejecutar `flutter analyze` ni `flutter test`**. No se informa ninguna salida inventada. Sí se verificó lo siguiente:

- Análisis sintáctico de los 63 archivos Dart con un parser de Dart: 0 errores. El mismo parser también da 0 errores sobre la versión original, lo que sirve de control.
- Cada llamada a plugins se contrastó con el código fuente real de **flutter_local_notifications 21.0.0** y **home_widget 0.10.0**, las versiones de `pubspec.lock`.

Resultado que se espera al correrlo:

- `flutter analyze --no-pub` → `No issues found!`
- `flutter test` → 55 tests declarados: 29 existentes + 26 nuevos. El encargo hablaba de 56; en el repositorio hay 29 declaraciones previas.

Si aparece algún aviso, lo más probable es de formato. Se arregla con `dart format lib test`.

## 6. Prueba rápida en teléfono (antes de la jornada con las 25 personas)

1. Crear una rutina para dentro de 2 minutos y bloquear el teléfono. Debe encenderse la pantalla y sonar la melodía. Probar "Recordar en 10 minutos" y luego "¡Comenzar mi rutina!".
2. Esperar el aviso de agua (o cambiar la hora del teléfono) y tocar "¡Sí, tomé agua! 💧" con la app cerrada. Al abrir Mi salud debe aparecer el vaso.
3. Agregar el widget "SOS Mi Autonomía" al escritorio. Con el PIN activo, el botón azul debe abrir el auxilio sin pedirlo.
4. Activar "Reducir movimiento": nada debe rebotar, ondular ni caer.
5. Activar "Alto contraste" y revisar al sol el inicio, la billetera y la barra de agua.
