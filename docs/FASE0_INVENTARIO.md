# Fase 0 — Inventario del volcado (codigo_completo.txt)

87 archivos leídos. Propósito = clases/enums declarados y primer comentario `///`. Dependencias = imports internos; paquetes externos.

| Archivo | Líneas | Propósito | Dependencias |
|---|---|---|---|
| `android/app/src/main/AndroidManifest.xml` | 126 | Permisos, actividades, receivers de widgets y notificaciones |  |
| `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java` | 110 | Registro automático de plugins |  |
| `android/app/src/main/kotlin/com/example/itsmylife/AgendaWidgetProvider.kt` | 147 | Widget Android de agenda |  |
| `android/app/src/main/kotlin/com/example/itsmylife/MainActivity.kt` | 69 | Actividad Flutter + canal nativo |  |
| `android/app/src/main/kotlin/com/example/itsmylife/SosWidgetProvider.kt` | 71 | Widget Android SOS (no se toca) |  |
| `android/app/src/main/res/drawable-v21/launch_background.xml` | 13 | Recurso / configuración |  |
| `android/app/src/main/res/drawable/badge_calendar_bg.xml` | 7 | Recurso / configuración |  |
| `android/app/src/main/res/drawable/checkbox_circle.xml` | 12 | Recurso / configuración |  |
| `android/app/src/main/res/drawable/ic_assistant_notification.xml` | 10 | Recurso / configuración |  |
| `android/app/src/main/res/drawable/ic_notification.xml` | 10 | Recurso / configuración |  |
| `android/app/src/main/res/drawable/launch_background.xml` | 13 | Recurso / configuración |  |
| `android/app/src/main/res/drawable/sos_boton_azul.xml` | 10 | Recurso / configuración |  |
| `android/app/src/main/res/drawable/sos_boton_rojo.xml` | 10 | Recurso / configuración |  |
| `android/app/src/main/res/drawable/sos_widget_background.xml` | 10 | Recurso / configuración |  |
| `android/app/src/main/res/drawable/widget_background.xml` | 10 | Recurso / configuración |  |
| `android/app/src/main/res/layout/agenda_widget.xml` | 181 | Recurso / configuración |  |
| `android/app/src/main/res/layout/sos_widget.xml` | 69 | Recurso / configuración |  |
| `android/app/src/main/res/raw/keep.xml` | 6 | Recurso / configuración |  |
| `android/app/src/main/res/values-night/styles.xml` | 19 | Recurso / configuración |  |
| `android/app/src/main/res/values/strings.xml` | 5 | Recurso / configuración |  |
| `android/app/src/main/res/values/styles.xml` | 19 | Recurso / configuración |  |
| `android/app/src/main/res/xml/agenda_widget_info.xml` | 11 | Recurso / configuración |  |
| `android/app/src/main/res/xml/sos_widget_info.xml` | 14 | Recurso / configuración |  |
| `lib/config/firebase_options.dart` | 63 | DefaultFirebaseOptions — Default [FirebaseOptions] for use with your Firebase apps. | pkg: firebase_core |
| `lib/core/mixins.dart` | 84 | (funciones de nivel superior) |  |
| `lib/core/state.dart` | 4 | (funciones de nivel superior) |  |
| `lib/core/theme.dart` | 321 | BotonGrande, TituloHoja, NotaPrivacidad — Permite mostrar avisos desde cualquier pantalla (simula una notificación). |  |
| `lib/core/widgets.dart` | 146 | LogoAplicacion, SpriteMoneda, _EstadoSpriteMoneda, MarcaInstitucional … — Logo de la app (assets/logo.png). |  |
| `lib/data/calendario/configuracion_bd.dart` | 59 | ConfiguracionBaseDatos — ================================================================ |  |
| `lib/data/calendario/modelos_calendario.dart` | 168 | EventoCalendario, TurnoCalendario — enum OrigenDato — De dónde viene un dato del calendario. |  |
| `lib/data/calendario/repositorio_calendario.dart` | 47 | ErrorBaseDatos — Contrato para leer y guardar turnos y eventos del calendario. |  |
| `lib/data/calendario/repositorio_local.dart` | 105 | RepositorioCalendarioLocal — Guarda turnos y eventos en el teléfono (SharedPreferences). | storage_service |
| `lib/data/calendario/repositorio_remoto.dart` | 149 | RepositorioCalendarioRemoto — Lee y guarda turnos y eventos en una base de datos a través de una API REST. |  |
| `lib/features/app/app_controllers.dart` | 3 | (funciones de nivel superior) |  |
| `lib/features/app/app_state.dart` | 1590 | PlantillaTarea, ElementoTarea, Deseo, Deposito … — enum TipoMovimiento, TipoRutina, Sexo — Menú de tareas para que elijan sin tener que escribir. | configuracion_bd, modelos_calendario, repositorio_calendario, repositorio_local, agenda_widget_service, storage_service … |
| `lib/features/ciclo/ciclo_menstrual.dart` | 227 | EstadoCiclo, SinDatos, EnRegla, Faltan … — Cálculo del calendario de la regla, inspirado en la app Flo. |  |
| `lib/features/pictogramas/catalogo_pictogramas.dart` | 263 | Pictograma — enum CategoriaPictograma — Grupos del catálogo. Cada uno tiene su color e ícono para el filtro. | theme |
| `lib/features/pictogramas/pantalla_auxilio_sos.dart` | 251 | PantallaAuxilioSos, _EstadoPantallaAuxilioSos — Pantalla de auxilio para mostrar en la calle (guardia de Metro, chofer o | state, theme, boton_fisico_spring; pkg: flutter_tts, url_launcher |
| `lib/features/pictogramas/pantalla_pictogramas.dart` | 305 | PantallaPictogramas, _EstadoPantallaPictogramas, _FiltroCategorias, _BotonFiltro … — Comunicador con pictogramas: al tocar una ficha el teléfono vibra, lee la | theme, boton_fisico_spring; pkg: flutter_tts |
| `lib/features/pictogramas/widgets/pictograma_card.dart` | 152 | PictogramaCard, SimboloPictograma — Ficha grande de un pictograma: dibujo arriba y nombre abajo sobre una | theme, widgets, catalogo_pictogramas |
| `lib/features/settings/settings_controller.dart` | 40 | ControladorConfiguracion — enum ResultadoCambioPin — Validación y cambio del PIN, independiente de la interfaz. | app_state, validaciones |
| `lib/features/tasks/tasks_controller.dart` | 23 | ControladorTareas — enum ResultadoAlternarTarea — Reglas y operaciones de la funcionalidad de tareas. | app_state |
| `lib/features/validaciones.dart` | 84 | Validaciones — Validaciones de entrada compartidas por las pantallas. |  |
| `lib/main.dart` | 355 | AplicacionItsMyLife, _EstadoAplicacionItsMyLife — Navegador raíz: permite abrir la alarma o el SOS encima de cualquier | pkg: firebase_auth, firebase_core, flutter_local_notifications, home_widget, shared_preferences |
| `lib/models/actividad_model.dart` | 39 | ActividadModel | pkg: cloud_firestore |
| `lib/models/clima_model.dart` | 252 | PronosticoClima, ClimaModel | pkg: cloud_firestore |
| `lib/models/evento_global_model.dart` | 33 | EventoGlobalModel | pkg: cloud_firestore |
| `lib/screens/alarma_emergente_screen.dart` | 529 | AlarmaEmergenteScreen, _EstadoAlarmaEmergente, PantallaPasosRutina, _EstadoPantallaPasosRutina … — Despertador a pantalla completa: aparece cuando llega la hora de una | state, theme, alarma_rutinas_service, boton_fisico_spring, celebracion_logro |
| `lib/screens/asistente_screen.dart` | 1267 | AsistenteScreen, AsistentePopUp, _AsistentePopUpState, _GatitoAvatarAnimado … — Abre el asistente como un Pop-Up / Modal interactivo sobre la pantalla actual. | state, theme, clima_model, evento_global_model, asistente_service, firestore_service … |
| `lib/screens/calendar.dart` | 1097 | PantallaCalendario, _EstadoPantallaCalendario, _TarjetaEventoGlobal, _TarjetaTurno … — Ícono de la barra: muestra si el calendario está conectado a la base de | validaciones, evento_global_model, mixins, phone_notification_service, firestore_service, state …; pkg: firebase_core |
| `lib/screens/crearrutina.dart` | 768 | PantallaCrearRutina, _EstadoPantallaCrearRutina, _RoutineCard, _PasoRutinaTile … | validaciones, mixins, phone_notification_service, celebracion_logro, state, theme |
| `lib/screens/cycle.dart` | 702 | PantallaCiclo, _EstadoPantallaCiclo, _CirculoEstado, _AvisoAnotado … — enum _TipoLeyenda — Calendario del ciclo menstrual inspirado en Flo. | state, theme |
| `lib/screens/entretenimiento.dart` | 836 | PantallaEntretenimiento, _PestanaSalidas, _PestanaJuegos, _TarjetaSOSPerdido … — enum _EnlacePictograma — Abre el comunicador ya filtrado y con la frase gigante a la vista. | catalogo_pictogramas, pantalla_auxilio_sos, pantalla_pictogramas, state, theme, widgets …; pkg: url_launcher |
| `lib/screens/health.dart` | 1095 | PantallaSalud, _TarjetaAlimentacion, _FichaHorario, _ChipComida … — Modo salud: registro de comidas del día (inspirado en FITIA) pensado para | mixins, state, theme, widgets, barra_agua_ondulante, boton_fisico_spring … |
| `lib/screens/home.dart` | 1211 | PantallaInicio, _CabeceraInicio, _TarjetaPictogramas, _TarjetaTiempoLibre … — Borde de 2 px puro cuando "Alto contraste" está activo (Parte 4.2). | clima_model, firestore_service, location_weather_service, boton_fisico_spring, clima_icono, state …; pkg: animations |
| `lib/screens/intro.dart` | 138 | PantallaPresentacion, _EstadoPantallaPresentacion, _Sello — Presentación animada (splash): moneda "Mi Autonomía" girando, sellos de | state, theme, widgets, coin_flip_widget; pkg: flutter_svg |
| `lib/screens/lock.dart` | 327 | PantallaBloqueo, _EstadoPantallaBloqueo, _TeclaCircular — Pantalla de entrada: PIN o biometría configurada en el dispositivo. | biometric_service, phone_notification_service, state, theme, widgets |
| `lib/screens/profile.dart` | 341 | PantallaPerfil, _EstadoPantallaPerfil | mixins, state, theme, agenda_widget_service; pkg: image_picker |
| `lib/screens/register.dart` | 280 | PantallaRegistro, _EstadoPantallaRegistro, _TarjetaSexo — Registro inicial: nombre de usuario y sexo biológico. | mixins, state, theme, widgets |
| `lib/screens/settings.dart` | 333 | PantallaConfiguracion, _EstadoPantallaConfiguracion, _TituloAccesibilidad, _AccesibilidadOpcion | settings_controller, mixins, state, theme |
| `lib/screens/tasks.dart` | 487 | PantallaTareas, _FichaTarea, _HojaAgregarTarea, _EstadoHojaAgregarTarea … — Lista de tareas diarias. Se pueden elegir desde un menú con íconos | tasks_controller, mixins, phone_notification_service, state, theme, widgets |
| `lib/screens/wishlist.dart` | 2071 | PantallaDeseos, _PestanaBilletera, _TarjetaGastosDesglosados, _FilaDesglose … — enum _AccionDeseo — Tono para textos/íconos con contraste garantizado en modo claro y oscuro. | mixins, state, theme, widgets, validaciones, celebracion_logro … |
| `lib/services/agenda_widget_service.dart` | 130 | AgendaWidgetService | app_state; pkg: home_widget |
| `lib/services/alarma_rutinas_service.dart` | 380 | AlarmaPlanificada, DatosAlarma, AlarmaRutinasService — enum RepeticionAlarma — Cómo se repite una alarma ya calculada. | state; pkg: flutter_local_notifications, shared_preferences, timezone |
| `lib/services/asistente_service.dart` | 114 | AsistenteService | pkg: flutter_tts, http, speech_to_text |
| `lib/services/biometric_service.dart` | 39 | BiometricService — enum BiometricAccess — Detecta y solicita la biometría configurada en el dispositivo. | pkg: local_auth |
| `lib/services/firestore_service.dart` | 62 | FirestoreService | actividad_model, clima_model, evento_global_model; pkg: cloud_firestore, firebase_auth |
| `lib/services/location_weather_service.dart` | 90 | LocalWeather, LocationWeatherService | pkg: geolocator, http |
| `lib/services/notification_service.dart` | 50 | NotificationService — Muestra avisos breves y accesibles dentro de la aplicación. |  |
| `lib/services/phone_notification_service.dart` | 538 | PhoneNotificationService | state, clima_model; pkg: flutter_local_notifications, flutter_timezone, shared_preferences, timezone |
| `lib/services/services.dart` | 4 | (funciones de nivel superior) |  |
| `lib/services/storage_service.dart` | 75 | StorageService — Acceso centralizado a los datos persistidos en el dispositivo. | pkg: flutter_secure_storage, shared_preferences |
| `lib/shared/widgets/barra_agua_ondulante.dart` | 377 | BarraAguaOndulante, _EstadoBarraAguaOndulante, _PintorAgua — Barra de agua "viva": un estanque con una onda sinusoidal (`sin(x + t)`) | state, theme |
| `lib/shared/widgets/boton_fisico_spring.dart` | 89 | BotonFisicoSpring, _EstadoBotonFisicoSpring — Contenedor táctil elástico: al apoyar el dedo se comprime (escala 0.94) | state |
| `lib/shared/widgets/celebracion_logro.dart` | 261 | CelebracionLogro, _CapaCelebracion, _EstadoCapaCelebracion, _Particula … — Lluvia de estrellas y confeti (1,5 s) para los grandes logros: | state, theme |
| `lib/shared/widgets/clima_icono.dart` | 130 | ClimaIcono | pkg: flutter_svg |
| `lib/shared/widgets/coin_flip_widget.dart` | 207 | CoinFlipWidget, _CoinFlipWidgetState | state; pkg: flutter_svg |
| `lib/shared/widgets/contador_animado.dart` | 57 | ContadorAnimado — Número que "corre" desde su valor anterior hasta el nuevo (odómetro) en | state |
| `lib/shared/widgets/tarjeta_clima_accesible.dart` | 73 | TarjetaClimaAccesible | clima_model |
| `pubspec.yaml` | 47 | Dependencias y assets |  |
| `test/alarma_rutinas_test.dart` | 270 | 18 pruebas | state, alarma_rutinas_service, phone_notification_service |
| `test/ciclo_menstrual_test.dart` | 74 | 8 pruebas | ciclo_menstrual |
| `test/hidratacion_background_test.dart` | 196 | 8 pruebas — Simula lo que hace `notificationTapBackground` (isolate de segundo plano) | state, phone_notification_service, storage_service; pkg: flutter_secure_storage, shared_preferences |
| `test/persistencia_personal_test.dart` | 66 | 1 pruebas | state, storage_service; pkg: flutter_secure_storage, shared_preferences |
| `test/regresiones_widget_test.dart` | 120 | 5 pruebas — Escribe como lo hace el teclado de Android: con región de "composing". | settings_controller, calendar, state, theme |
| `test/repositorio_remoto_test.dart` | 147 | 5 pruebas — Prueba el conector con un servidor falso que imita a PostgREST/Supabase. | configuracion_bd, modelos_calendario, repositorio_calendario, repositorio_remoto |
| `test/validaciones_test.dart` | 93 | 12 pruebas | validaciones |


## Archivos a tocar por fase

| Fase | Archivos nuevos | Archivos existentes (cambio aditivo) |
|---|---|---|
| A — Asistente | `lib/features/asistente/respuesta_asistente.dart`, `cliente_asistente.dart`, `test/asistente_test.dart` | `lib/services/asistente_service.dart` (parámetros opcionales, try/catch de voz; `preguntar` conserva su firma), `lib/screens/asistente_screen.dart` (parámetros opcionales, error con reintento, contraste) |
| B — Mi día | `lib/features/mi_dia/{adaptivo, constantes_remedios, mi_dia_logica, reloj_mi_dia, pantalla_mi_dia, tarjeta_ahora_inicio}.dart`, `test/mi_dia_logica_test.dart`, `test/mi_dia_widget_test.dart` | `lib/screens/tasks.dart` (PantallaTareas abre Mi día; nueva función `abrirHojaAgregarTarea`), `lib/screens/home.dart` ("listas" → "completadas"; tarjeta "Ahora" tras `kMostrarAhoraEnInicio = false`) |
| C — Pictogramas y Metro | `lib/features/pictogramas/opciones_pictograma.dart`, `datos_opciones.dart`, `test/pictogramas_jerarquicos_test.dart` | `catalogo_pictogramas.dart` (pictogramas `metro_l2…l5`, `metro_l4a`), `pantalla_pictogramas.dart` (panel de 2 niveles) |
| D — Logros | `lib/features/logros/*` (modelo, cálculo, `PantallaLogros`, trofeos con CustomPainter), `test/logros_test.dart` | `pantalla_mi_dia.dart` (acceso "Logros") |
| E — Drawer de Salud | — | `lib/screens/health.dart` (solo si se verifica que el contenido del ciclo sigue accesible desde el cuerpo) |
| F — Entretenimiento | F0: informe de auditoría; luego según aprobación, `test/entretenimiento_test.dart` | `lib/screens/entretenimiento.dart` (sin tocar Firestore ni su contenido) |
| G — Accesibilidad / rendimiento | — | Pantallas tocadas en A–F |

## Archivos que NO se tocan
`alarma_rutinas_service.dart`, `alarma_emergente_screen.dart`, `pantalla_auxilio_sos.dart`, `SosWidgetProvider.kt`, `lock.dart` y lógica de PIN, billetera y ahorros (`wishlist.dart` y su estado), `ciclo_menstrual.dart`, `phone_notification_service.dart`, `firestore_service.dart`, `firestore.rules`, modelos y persistencia de `app_state.dart`, `main.dart`.

## Verificaciones hechas
- `PantallaInicio({super.key, required this.onLock})`, usada 2 veces en `main.dart` (líneas 344 y 346).
- "X de Y listas": 2 apariciones (`tasks.dart:82`, `home.dart:66`). Ambas reemplazadas en la Fase B.
- `weekdays` de Rutina usa 1–7 (`DateTime.weekday`, lunes = 1).
- `ElementoTarea` no tiene id ni fecha: son tareas "de hoy".
- `calendarEvents` incluye eventos generados por las rutinas (`OrigenDato.rutina`): Mi día los omite para no duplicar.
- `DatosAlarma` exige `rutinaId`: `AlarmaRutinasService.posponer` es solo para rutinas, no para tareas.
- La escala de texto x1.18 se aplica globalmente en `main.dart` (línea 331): todas las pantallas la heredan.
- `PantallaInicio` crea `FirestoreService()` en `_TarjetaClimaInicio`: no se puede renderizar en un widget test sin Firebase.
- El volcado no incluye el código del Worker del asistente ni una lista de estaciones de Metro.
- `PantallaAntesDeSalir` / rama `feature/antes-de-salir`: no existen en el volcado.

## Supuestos
- La versión de alarmas del volcado (DatosAlarma, ranuraPosponer = 8) es la vigente.
- Asistente: si falla la red pero existe una respuesta local para esa pregunta, se muestra esa respuesta (comportamiento previo conservado).
- Mi día: solo las **tareas** pueden ir a la tarjeta urgente (rutinas y eventos no se marcan con un toque). Los **eventos** se muestran pero no cuentan en "X de Y completadas", porque no se completan.
- Posponer "En 10 min" es solo en pantalla (en memoria) y el máximo `kMaxPosponer` aplica a todos los ítems, no solo a remedios.
- Un ítem es remedio si su sprite es `remedios` o su título contiene "remedio", "medicamento" o "pastilla".
- `kMaxAtrasoRemedioMin = 120` y `kMaxPosponer = 3` son PLACEHOLDER: MINSAL y OMS no publican una ventana general para dosis olvidadas.

## B3. Convergencia de la tira semanal con el calendario
**Recomendación: mantenerlos separados por ahora.** La tira de Mi día solo necesita la semana actual y un día elegido; el calendario maneja meses, turnos y eventos remotos con su propio estado (`_EstadoPantallaCalendario`). Compartir el selector obligaría a tocar el estado interno del calendario, lo que la regla de no cambiar lógica existente impide. Lo que sí se puede compartir sin riesgo es la función pura `diasDeLaSemana` y las abreviaturas `kAbreviaturasDia`. Riesgos de convergir: regresiones en el calendario (BUG-01/11 del test de regresión), y que la semana de la tira (lunes–domingo) y la grilla del calendario queden desalineadas si una cambia.
