# Mi Autonomía (It's My Life)

**Mi Autonomía** es una aplicación móvil diseñada para acompañar la vida diaria e independiente de personas jóvenes y adultas con síndrome de Down o discapacidad intelectual, con enfoque en **Lectura Fácil**, accesibilidad cognitiva y trato digno en español de Chile.

Funciona **sin necesidad de conexión permanente a internet** (*offline-first*), guarda los datos personales de forma privada en el teléfono y ofrece apoyo visual, sonoro (lectura en voz alta) y táctil en cada pantalla.

> 📖 ¿Buscas una guía paso a paso para aprender a usarla? Revisa el **[Manual de Usuario](MANUAL_USUARIO.md)**.

---

## Qué incluye la aplicación

| Módulo | Qué permite hacer |
| :--- | :--- |
| **Inicio** | Resumen claro del día, clima de tu comuna en Santiago con recomendación literal de vestimenta, acceso rápido al Asistente y navegación a cada módulo. |
| **Mi día** | Lista de tareas diarias con pictogramas, rutinas paso a paso y despertador con alarma a pantalla completa. |
| **Mi salud** | Control de hidratación con **meta diaria personalizable** (o desactivable según indicación del equipo de salud), barra animada y **tope preventivo de seguridad en el contador (12 vasos / 3,0 L)** con aviso suave desde el vaso 10; registro de 5 comidas diarias (Desayuno, Almuerzo, Once, Cena y Colación) con sprites pixel art; contador de pasos y registro de sueño; módulo **Mis remedios** con horario, foto de la caja y confirmación en 1 toque; y seguimiento privado de **Mi ciclo**. |
| **Mis ahorros** | Billetera personal con registro de ingresos y gastos, metas de ahorro (**Mis deseos**) con progreso visual, y **Calculadora visual de vuelto en pesos chilenos (CLP)** con billetes y monedas reales. |
| **Mi calendario** | Agenda mensual con eventos personales, **turnos laborales** (fijos y por fecha), rutinas y feriados oficiales de Chile. |
| **Mis pictogramas** | Comunicador visual con voz en español de Chile (transporte, comidas típicas chilenas, salud, ayuda) y **Guía paso a paso "Cómo llegar" en el Metro de Santiago** (las 7 líneas, priorizando menos combinaciones). |
| **Mi tiempo libre** | Panoramas accesibles en Santiago, actividades para casa, mapa con ubicación real y botón de auxilio **SOS** accesible sin PIN. |
| **Mi asistente** | Asistente interactivo por voz o texto que responde sobre clima, ropa, tareas, calendario, **feriados y turnos laborales**, ahorros y agua; además permite **ejecutar acciones directas con confirmación en 1 toque** (anotar agua, agregar tareas, registrar gastos o ingresos). |
| **Widgets de Android** | Widget de Agenda y Agua en la pantalla principal (con antispam y límite diario) y Widget SOS 2×2 de acceso inmediato. |

---

## Accesibilidad y diseño inclusivo

- **Estándar WCAG 2.2 AA/AAA y SENADIS Chile:** botones grandes (mínimo `48–56 dp`), lenguaje directo en segunda persona, sin términos infantilizantes ni palabras partidas en pantalla.
- **Ajustes reactivos al instante:** modo oscuro, 3 tamaños de letra (`Normal`, `Grande`, `Muy grande`), alto contraste, reducción de animaciones, lectura automática y velocidad de voz se aplican de inmediato sin cerrar ni reiniciar la app.
- **Compatibilidad nativa 60 Hz y 120 Hz:** fluida en teléfonos comerciales de 60 Hz, 90 Hz y 120 Hz (LTPO y tasa fija); al activar *"Menos movimiento"* cambia automáticamente a 60 Hz.
- **Privacidad primero:** el PIN personal se almacena de forma segura en el dispositivo y el modo manual permite usar el asistente 100% sin internet.

---

## Tecnologías principales

- **Flutter 3.47+ / Dart 3.13+** (Android e iOS)
- **Almacenamiento local:** `shared_preferences` y `flutter_secure_storage`
- **Voz y accesibilidad:** `flutter_tts` (es-CL) y `speech_to_text`
- **Notificaciones, sensores y mapas:** `flutter_local_notifications`, `home_widget`, `pedometer`, `geolocator`, `flutter_map`
- **Servicios en la nube (opcionales con respaldo local):** Firebase (Auth anónimo y Firestore con reglas de solo lectura), Cloudflare Workers (asistente contextual e integración de clima) y **pipelines automatizadas en Python + GitHub Actions** (`actualizar_clima.py`, `actualizar_feriados.py`, `actualizar_actividades.py` con traducción automática al español).
- **Integraciones nativas Android (Kotlin):** selector nativo de contacto de emergencia (`ContactsContract`), control de tasa de refresco 60/120 Hz y widgets de escritorio.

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

### Generar APK de producción (Android)
```bash
flutter build apk --release
```
El archivo generado queda en `build/app/outputs/flutter-apk/app-release.apk`.

---

## Documentación adicional

- **[Manual de Usuario (Lectura Fácil)](MANUAL_USUARIO.md):** guía paso a paso para personas usuarias, familias y grabación de video tutorial.
- **[Estándar de Inclusión y Accesibilidad (SENADIS / WCAG 2.2 / Ley 21.719)](ESTANDAR_INCLUSION_DOWN_SENADIS.md):** marco normativo, criterios medibles C1–C17, evidencia de pruebas y protocolo de validación con usuarios.
