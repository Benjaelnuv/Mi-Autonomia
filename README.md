# Mi Autonomía (It's My Life)

**Mi Autonomía** es una aplicación móvil diseñada para acompañar la vida diaria e independiente de personas jóvenes y adultas con síndrome de Down o discapacidad intelectual, con enfoque en **Lectura Fácil**, accesibilidad cognitiva y trato digno en español de Chile.

Funciona **sin necesidad de conexión permanente a internet** (*offline-first*), guarda los datos personales de forma privada en el teléfono y ofrece apoyo visual, sonoro (lectura en voz alta) y táctil en cada pantalla.

> 📖 ¿Buscas una guía paso a paso para aprender a usarla? Revisa el **[Manual de Usuario](MANUAL_USUARIO.md)**.
>
> 📦 **Descargar última versión Android (APK ~21 MB):** [Mi-Autonomia.apk (descarga directa)](https://github.com/Benjaelnuv/Mi-Autonomia/releases/latest/download/Mi-Autonomia.apk) · [Ver Releases](https://github.com/Benjaelnuv/Mi-Autonomia/releases)

---

## Qué incluye la aplicación

| Módulo | Qué permite hacer |
| :--- | :--- |
| **Inicio** | Resumen claro del día, clima de tu comuna en Santiago con recomendación literal de vestimenta, aviso accesible cuando existe una actualización disponible, acceso rápido al Asistente y navegación a cada módulo. |
| **Mi día** | Lista de tareas diarias con pictogramas, rutinas paso a paso y despertador con alarma a pantalla completa. |
| **Mi salud** | Control de hidratación con **meta diaria personalizable** (o desactivable según indicación del equipo de salud), barra animada y **tope preventivo de seguridad en el contador (12 vasos / 3,0 L)** con aviso suave desde el vaso 10; registro de 5 comidas diarias (Desayuno, Almuerzo, Once, Cena y Colación) con sprites pixel art; contador de pasos y registro de sueño; módulo **Mis remedios** con horario, foto de la caja y confirmación en 1 toque; y seguimiento privado de **Mi ciclo**. |
| **Mis ahorros** | Billetera personal con registro de ingresos y gastos, metas de ahorro (**Mis deseos**) con progreso visual, y **Calculadora visual de vuelto en pesos chilenos (CLP)** con billetes y monedas reales. |
| **Mi calendario** | Agenda mensual con eventos personales, **turnos laborales** (fijos y por fecha), rutinas y feriados oficiales de Chile (sin desfase UTC). |
| **Mis pictogramas** | Comunicador visual con voz en español de Chile (transporte, comidas típicas chilenas, salud, ayuda) y **Guía paso a paso "Cómo llegar" en el Metro de Santiago** (las 7 líneas, priorizando menos combinaciones). |
| **Mi tiempo libre** | Panoramas accesibles en Santiago, catálogo **En casa** conectado a Firestore (actualizado mensualmente con películas, videojuegos accesibles y actividades offline-first), mapa con ubicación real y botón de auxilio **SOS** accesible sin PIN. |
| **Mi asistente** | Asistente interactivo por voz o texto que responde sobre clima, ropa, tareas, calendario, **feriados y turnos laborales**, ahorros y agua; además permite **ejecutar acciones directas con confirmación en 1 toque** (anotar agua, agregar tareas, registrar gastos o ingresos). |
| **Widgets de Android** | Widget de Agenda y Agua en la pantalla principal (con antispam y límite diario) y Widget SOS 2×2 de acceso inmediato. |
| **Actualizaciones in-app** | Al abrir la aplicación verifica nuevas versiones en **GitHub Releases** y guía la descarga e instalación **nativa dentro de la app** (sin abrir Chrome), con barra de progreso en tiempo real, lectura en voz alta y 3 pasos bajo estándar **SENADIS / Lectura Fácil**, conservando todos los datos. |

---

## Accesibilidad, rendimiento y eficiencia energética

- **Estándar WCAG 2.2 AA/AAA y SENADIS Chile:** botones grandes (mínimo `48–56 dp`), lenguaje directo en segunda persona, sin términos infantilizantes ni palabras partidas en pantalla (`NoSplitText` con cota rápida `O(n)` y caché LRU).
- **Voz (TTS) humana y térmicamente eficiente:** motor único compartido en toda la app (`TtsService` singleton), selección automática de voces neurales locales de Android (`com.google.android.tts` sin tráfico de red ni modelos pesados), selector de voz en **Ajustes**, pausas naturales con expansión de unidades/precios/horas y detención inmediata al pasar a segundo plano.
- **Ajustes reactivos al instante:** modo oscuro, 3 tamaños de letra (`Normal`, `Grande`, `Muy grande`), alto contraste, reducción de animaciones, lectura automática, tipo de voz y velocidad se aplican de inmediato sin reiniciar la app.
- **Fluidez real a 60 Hz / 120 Hz con bajo consumo de batería:** soporte nativo LTPO/120 Hz (`MainActivity.kt` libera la tasa alta en `onPause()`), **0 FPS en reposo** (sin animaciones infinitas quemando GPU), capas aisladas con `RepaintBoundary`, reconstrucción selectiva del `MaterialApp` raíz, *debounce* de notificaciones nativas, pausa automática del chequeo DNS en segundo plano y caché de 30 min + `getLastKnownPosition()` para el clima local.
- **APK liviano (~21 MB):** compilación con R8 (`isMinifyEnabled` + `isShrinkResources`), reglas ProGuard seguras (`android/app/proguard-rules.pro`), compresión de librerías nativas `.so`, filtro de recursos a español (`es`), símbolos separados (`--split-debug-info`) y soporte para 100 % de teléfonos Android reales (`arm64-v8a` y `armeabi-v7a`, excluyendo `x86_64`).
- **Privacidad primero:** el PIN personal se almacena de forma segura en el dispositivo y el modo manual permite usar el asistente 100 % sin internet.

---

## Tecnologías principales

- **Flutter 3.47+ / Dart 3.13+** (Android e iOS)
- **Almacenamiento local:** `shared_preferences` y `flutter_secure_storage`
- **Voz y accesibilidad:** `flutter_tts` (voces neurales locales `es-CL` / LatAm con motor único) y `speech_to_text`
- **Notificaciones, sensores, mapas y actualizaciones:** `flutter_local_notifications`, `home_widget`, `pedometer`, `geolocator`, `flutter_map`, `url_launcher`, `ActualizacionService` (API pública de GitHub Releases)
- **Servicios en la nube (opcionales con respaldo local):** Firebase (Auth anónimo y Firestore con reglas de solo lectura), Cloudflare Workers (asistente contextual e integración de clima) y **pipelines automatizadas en Python + GitHub Actions** (`actualizar_clima.py`, `actualizar_feriados.py`, `actualizar_actividades.py` con traducción automática al español).
- **Integraciones nativas Android (Kotlin) y empaquetado:** selector nativo de contacto de emergencia (`ContactsContract`), control adaptativo de refresco 60/120 Hz, widgets de escritorio y optimización R8/ProGuard (`proguard-rules.pro`).

---

## Instalación y compilación (desarrolladores)

### Requisitos
- Flutter SDK `>= 3.47.0`
- Android Studio / Android SDK (compileSdk `37`) y JDK `17` o `21`

### Ejecutar en desarrollo
```bash
flutter pub get
flutter run
```

### Verificar calidad y pruebas automatizadas
El proyecto cuenta con **400+ pruebas** (unitarias, de widgets y pruebas de caja negra sin desbordes en `320 / 360 / 412 dp` con escalas de texto `1.0x` a `2.0x`):
```bash
flutter analyze
flutter test
```

### Generar APK optimizado de producción (~21 MB, Android ARM 32/64 bits)
```bash
flutter build apk --release --target-platform android-arm,android-arm64 --split-debug-info=build/app/outputs/symbols
```
El archivo generado queda en `build/app/outputs/flutter-apk/app-release.apk` (copiable como `Mi-Autonomia.apk` para publicar en GitHub Releases con `gh release create`).

---

## Documentación adicional

- **[Manual de Usuario (Lectura Fácil)](MANUAL_USUARIO.md):** guía paso a paso para personas usuarias, familias y grabación de video tutorial.
- **[Estándar de Inclusión y Accesibilidad (SENADIS / WCAG 2.2 / Ley 21.719)](ESTANDAR_INCLUSION_DOWN_SENADIS.md):** marco normativo, criterios medibles C1–C17, evidencia de pruebas y protocolo de validación con usuarios.
