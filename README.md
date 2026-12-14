<div align="center">

<img src="assets/logo.png" alt="Logo de Mi Autonomía — It's My Life" width="116" />

# It's My Life — Mi Autonomía

**Aplicación móvil *offline-first* diseñada para fortalecer la vida independiente de personas jóvenes y adultas, con accesibilidad cognitiva real, Lectura Fácil y voz natural en español de Chile.**

<p>
  <a href="https://github.com/Benjaelnuv/Mi-Autonomia/releases/latest">
    <img src="https://img.shields.io/github/v/release/Benjaelnuv/Mi-Autonomia?include_prereleases&style=for-the-badge&label=Versi%C3%B3n&color=0D47A1" alt="Última versión" />
  </a>
  <img src="https://img.shields.io/badge/Flutter-3.47%2B-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter 3.47+" />
  <img src="https://img.shields.io/badge/Dart-3.13%2B-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart 3.13+" />
  <img src="https://img.shields.io/badge/Android-ARM64%20%7C%20ARMv7-3DDC84?style=for-the-badge&logo=android&logoColor=black" alt="Android" />
  <img src="https://img.shields.io/badge/Pruebas-597%20aprobadas-1B7A36?style=for-the-badge" alt="597 pruebas aprobadas" />
  <img src="https://img.shields.io/badge/APK%20Release-~23.8%20MB-0369A1?style=for-the-badge" alt="APK ~23.8 MB" />
  <img src="https://img.shields.io/badge/Derechos-APM%20%26%20USS%20(VCM)-4F46E5?style=for-the-badge" alt="Derechos Corporación Apertura para el Mañana y Universidad San Sebastián" />
</p>

<p>
  <a href="https://github.com/Benjaelnuv/Mi-Autonomia/releases/latest/download/Mi-Autonomia.apk"><strong>Descargar APK Android</strong></a>
  &nbsp;·&nbsp;
  <a href="docs/Manual_de_Uso_Its_My_Life.pdf"><strong>Manual de Uso (PDF)</strong></a>
  &nbsp;·&nbsp;
  <a href="MANUAL_USUARIO.md"><strong>Guía Rápida</strong></a>
  &nbsp;·&nbsp;
  <a href="ESTANDAR_INCLUSION_DOWN_SENADIS.md"><strong>Estándar de Accesibilidad</strong></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/Benjaelnuv/Mi-Autonomia/releases"><strong>Releases</strong></a>
</p>

</div>

---

> [!TIP]
> **Instalación directa y actualizaciones dentro de la app:** descarga [`Mi-Autonomia.apk`](https://github.com/Benjaelnuv/Mi-Autonomia/releases/latest/download/Mi-Autonomia.apk) en tu teléfono Android. Cuando exista una nueva versión, la aplicación la descarga e instala desde la misma interfaz conservando todos tus datos locales.

## ¿Por qué existe este proyecto?

La mayoría de las apps de productividad asumen lectura rápida, menús densos y conexión constante a internet. **Mi Autonomía** invierte esa lógica para acompañar el día a día real de personas adultas con síndrome de Down o discapacidad intelectual:

- **Comprensión sin fricción:** lenguaje directo y respetuoso para adultos en segunda persona, botones táctiles mínimos de `48–56 dp`, cero palabras partidas (`NoSplitText`) y relojes 100 % digitales.
- **Voz humana y dictado universal:** motor TTS neural local optimizado para español de Chile (`"mil pesos"`, `"Línea 4 A"`, `"una en punto"`) y botón de dictado voz a texto disponible en cada campo de escritura no secreto.
- **Offline-First y privacidad:** agenda, dinero, remedios, pictogramas y guía del Metro de Santiago funcionan sin internet guardando la información en el propio teléfono.
- **Fluidez y batería real:** arquitectura de `0 FPS` en reposo, soporte adaptativo `60 / 120 Hz` LTPO en Android y APK optimizado de ~23.8 MB.

---

## Módulos principales

| Módulo | Capacidades clave |
| :--- | :--- |
| **Inicio** | Resumen contextual **«Ahora en tu día»**, clima por comuna de Santiago con sugerencia práctica de vestimenta, acceso rápido al Asistente, perfil y verificación de actualizaciones in-app. |
| **Mis tareas (`Mi día`)** | Planificación diaria y **multi-semana (`-4` a `+12` semanas)** con indicadores de días ocupados, creación inclusiva por **dibujos, voz o texto**, **5 sonidos personalizados por categoría** con vista previa y rutinas paso a paso con alarma a pantalla completa. |
| **Mis pictogramas** | Comunicador visual 100 % offline con lectura en voz alta en 1 toque, tarjetas personalizables por voz o texto y **Guía de viaje del Metro de Santiago** (las 7 líneas con menor cantidad de combinaciones). |
| **Mi salud** | Control de hidratación con meta diaria personalizable y respuesta desde la notificación, registro de comidas, **Mis remedios** con foto de caja/pastilla y alerta sonora dedicada, contador de pasos, sueño y **Mi ciclo** opcional. |
| **Mi calendario** | Agenda mensual sincronizada con *Mi día*, feriados oficiales de Chile, **cumpleaños destacado con celebración especial**, eventos con aviso anticipado y **turnos laborales flexibles por día o cubiertos puntuales**. |
| **Mi dinero** | Gestión intuitiva por **semáforo** (verde ingresos, amarillo metas de ahorro, rojo gastos/retiros) y **Calculadora de vuelto en pesos chilenos (CLP)** con billetes y monedas reales. |
| **Mi tiempo libre** | Minijuegos accesibles al inicio (**Camino de números** y **Rompecabezas**), recomendaciones y catálogo mensual **separados por género**, panoramas en Santiago, mapa de ubicación y acceso directo a **Pedir ayuda (SOS)**. |
| **Mi asistente** | Consultas por voz con detección automática de silencio o escritura sobre clima, agenda, ahorros, agua y turnos, con acciones confirmables en 1 toque y aviso **Sin conexión**. |

---

## Widgets nativos de Android

Tres widgets independientes para la pantalla de inicio del teléfono, utilizables **sin abrir la app ni ingresar PIN**:

| Widget | Tamaño | Funciones directas |
| :--- | :---: | :--- |
| **Mi día y tareas** | `4×2` | Muestra pendientes del día, permite tacharlos con un toque, sumar `+1` vaso de agua y ver saldo y próximo evento. |
| **Pictogramas Mi Autonomía** | `2×2` | Cuadrícula de acceso inmediato a **Pictogramas**, **Ayuda**, **Agua** y **Casa** con lectura automática. |
| **SOS Mi Autonomía** | `2×2` | Llamada o marcado directo al contacto de apoyo configurado y pantalla de auxilio de alto contraste. |

---

## Arquitectura general

```mermaid
flowchart LR
    UI["Pantallas Flutter\n(Lectura Fácil · BotonArmonioso · 320dp–2.0x)"] --> State["EstadoAplicacion\n(Provider / Estado Reactivo)"]
    State --> Local["Almacenamiento Local\nSharedPreferences + SecureStorage"]
    UI --> Voice["Motor de Voz\nTtsService (Singleton) + SttService (VAD)"]
    Voice --> Norm["SpeechTextNormalizer\nes-CL natural"]
    State --> Native["Capa Nativa Android (Kotlin)\nMainActivity + BroadcastReceivers"]
    Native --> Widgets["Widgets 4x2 / 2x2\nAgenda · Pictogramas · SOS"]
    Native --> Device["Hardware y Sistema\nSonidos .wav · Notificaciones · 120Hz · Contactos · APK Installer"]
    State -. "Opcional / Online" .-> Cloud["Servicios Externos\nFirebase Firestore + GitHub Releases + Clima"]
```

<details>
<summary><strong>Ver estructura del repositorio</strong></summary>

```text
Mi_Autonomia_Kirksaso/
├── android/app/src/main/
│   ├── kotlin/com/example/itsmylife/   # MainActivity, AgendaWidgetProvider, PictogramasWidgetProvider, SosWidgetProvider
│   └── res/
│       ├── layout/                     # Layouts RemoteViews de los 3 widgets
│       ├── raw/                        # Sonidos personalizados (.wav) + alarma_suave + keep.xml
│       └── xml/                        # Proveedores de widgets, FileProvider y shortcuts
├── assets/                             # Logo, mascota del asistente, pictogramas, sprites pixel art y clima
├── docs/                               # Manual de Uso en PDF, informes de auditoría y esquema SQL de referencia
├── lib/
│   ├── config/                         # Configuración Firebase
│   ├── core/                           # Estado global, tema, tokens visuales y utilidades base
│   ├── data/                           # Comunas de Santiago y feriados oficiales de Chile
│   ├── features/                       # Lógica desacoplada por dominio (mi_dia, pictogramas, economia, salud, ciclo, logros)
│   ├── models/                         # Modelos de dominio
│   ├── screens/                        # Pantallas principales y hojas modales modularizadas
│   ├── services/                       # Notificaciones, sonidos, TTS/STT, actualización in-app, pasos y clima
│   └── shared/                         # Sistema de diseño armonioso, selector horario digital y dictado por voz
└── test/                               # 597 pruebas (unitarias, caja negra, estabilidad, accesibilidad y zero-overflow)
```

</details>

---

## Ingeniería, accesibilidad y calidad

- **Estándar verificable:** pruebas automatizadas de no desborde en anchos de `320 dp`, `360 dp` y `412 dp` escalando tipografía desde `1.0x` hasta `2.0x`.
- **Calidad estática y funcional:** `flutter analyze` con **0 problemas** y **597 / 597 pruebas aprobadas** (batería unitaria, de widgets, caja negra en `320–412 dp` y validación estructural `RemoteViews`, generada y ampliada con apoyo de IA bajo criterios propios de validación).
- **Empaquetado optimizado:** minificación y reducción de recursos con R8 (`android/app/proguard-rules.pro`), compresión de librerías `.so`, filtrado de recursos al español y separación de símbolos de depuración (`~23.8 MB`).

---

## Stack tecnológico

| Capa | Herramientas |
| :--- | :--- |
| **Framework y lenguaje** | Flutter `3.47+` · Dart `3.13+` · Kotlin (Android SDK 37) |
| **Persistencia y seguridad** | `shared_preferences` · `flutter_secure_storage` · `local_auth` |
| **Voz y notificaciones** | `flutter_tts` · `speech_to_text` · `flutter_local_notifications` · `timezone` |
| **Dispositivo y widgets** | `home_widget` · `pedometer` · `geolocator` · `image_picker` · `flutter_map` |
| **Nube y automatización** | Firebase (`firebase_auth`, `cloud_firestore`) · GitHub Releases · Python workflows (`actualizar_*.py`) |

---

## Desarrollo local

### Prerrequisitos
- **Flutter SDK** `>= 3.47.0` (`Dart >= 3.13.0`)
- **Android Studio / Android SDK** (`compileSdk 37`) y **JDK 17**

### Comandos principales

```bash
# 1. Instalar dependencias
flutter pub get

# 2. Ejecutar en dispositivo o emulador
flutter run

# 3. Análisis estático y batería completa de pruebas (597 tests)
flutter analyze
flutter test
```

<details>
<summary><strong>Compilar APK de producción optimizado (~23.8 MB)</strong></summary>

```bash
flutter build apk --release \
  --target-platform android-arm,android-arm64 \
  --split-debug-info=build/app/outputs/symbols
```

El instalador final queda en `build/app/outputs/flutter-apk/app-release.apk`.

</details>

---

## Documentación disponible

| Recurso | Descripción |
| :--- | :--- |
| **[Manual de Uso Didáctico (PDF)](docs/Manual_de_Uso_Its_My_Life.pdf)** | Guía visual paso a paso de 8 páginas para jóvenes, adultos, familias, personas de apoyo y fundaciones. |
| **[Manual de Usuario (Markdown)](MANUAL_USUARIO.md)** | Guía de referencia rápida por pantalla y flujo de uso. |
| **[Estándar de Inclusión y Accesibilidad](ESTANDAR_INCLUSION_DOWN_SENADIS.md)** | Marco de diseño inclusivo, criterios C1–C17 y protocolo de validación. |
| **[Esquema de Calendario (SQL)](docs/base_de_datos/esquema_calendario.sql)** | Modelo relacional documentado de eventos, turnos y rutinas. |

---

## Derechos y titularidad

Los derechos institucionales de uso, distribución, mantenimiento y evolución de **It's My Life — Mi Autonomía** se encuentran otorgados formalmente a la **Corporación Apertura para el Mañana (APM)** junto con la **Universidad San Sebastián (USS — Vinculación con el Medio)** en el marco del **Proyecto Colaborativo «Trascender» (ID:5711)**. Consulta los términos completos en [`LICENSE`](LICENSE).

---

<div align="center">
  <sub>© 2026 Corporación Apertura para el Mañana (APM) · Universidad San Sebastián (USS) — Vinculación con el Medio · Accesibilidad cognitiva, autonomía y trato digno</sub>
</div>
