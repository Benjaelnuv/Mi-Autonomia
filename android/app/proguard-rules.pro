# Reglas R8 / ProGuard seguras para Mi Autonomía (Flutter + Firebase + Notificaciones + Widgets)

# Clases propias de Android (MainActivity y AppWidgets del escritorio)
-keep class com.example.itsmylife.** { *; }

# Flutter embedding y canales nativos
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# flutter_local_notifications (serialización Gson + receptores de alarmas y boot)
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class * extends com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer

# home_widget
-keep class es.antonborri.home_widget.** { *; }

# local_auth / biometría
-keep class androidx.biometric.** { *; }

# speech_to_text / flutter_tts / pedometer
-keep class com.csdcorp.speech_to_text.** { *; }
-keep class com.tundralabs.fluttertts.** { *; }
-keep class com.example.pedometer.** { *; }
