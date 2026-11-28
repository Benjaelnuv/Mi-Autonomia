package com.example.itsmylife

import android.Manifest
import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.provider.ContactsContract
import android.view.Display
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs

// local_auth exige FragmentActivity; con FlutterActivity la biometría
// siempre fallaba con "no_fragment_activity" (BUG-10). NO cambiar la herencia.
class MainActivity : FlutterFragmentActivity() {

    companion object {
        private const val CANAL_SOS = "itsmylife/sos"
        private const val CANAL_DISPLAY = "itsmylife/display"
        private const val CANAL_CONTACTOS = "itsmylife/contactos"
        private const val CODIGO_PERMISO_LLAMADA = 4201
        private const val CODIGO_ELEGIR_CONTACTO = 4202
        private const val TOPE_ALTA_FRECUENCIA_HZ = 120.5f
    }

    private var preferirAltaFrecuencia: Boolean = true
    private var resultadoContactoPendiente: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        aplicarFrecuenciaPantalla(preferirAltaFrecuencia)
    }

    override fun onResume() {
        super.onResume()
        aplicarFrecuenciaPantalla(preferirAltaFrecuencia)
    }

    override fun onPause() {
        super.onPause()
        // Libera la fijación de 120 Hz al pasar a segundo plano para permitir
        // ahorro energético del sistema / LTPO.
        try {
            val params = window.attributes
            if (params.preferredDisplayModeId != 0 || params.preferredRefreshRate != 0f) {
                params.preferredDisplayModeId = 0
                params.preferredRefreshRate = 0f
                window.attributes = params
            }
        } catch (_: Throwable) {
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_SOS)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "solicitarPermisoLlamada" -> {
                        val concedido = ContextCompat.checkSelfPermission(
                            this, Manifest.permission.CALL_PHONE
                        ) == PackageManager.PERMISSION_GRANTED
                        if (!concedido) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.CALL_PHONE),
                                CODIGO_PERMISO_LLAMADA
                            )
                        }
                        result.success(concedido)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_DISPLAY)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "configurarFrecuencia" -> {
                        val preferir = call.argument<Boolean>("preferirAltaFrecuencia") ?: true
                        preferirAltaFrecuencia = preferir
                        val hz = aplicarFrecuenciaPantalla(preferir)
                        result.success(hz.toDouble())
                    }
                    "obtenerFrecuenciaActual" -> {
                        val hz = obtenerDisplayActivo()?.refreshRate ?: 60f
                        result.success(hz.toDouble())
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_CONTACTOS)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "elegirContacto" -> {
                        resultadoContactoPendiente?.success(null)
                        resultadoContactoPendiente = result
                        try {
                            val intent = Intent(
                                Intent.ACTION_PICK,
                                ContactsContract.CommonDataKinds.Phone.CONTENT_URI
                            )
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, CODIGO_ELEGIR_CONTACTO)
                        } catch (_: Throwable) {
                            resultadoContactoPendiente = null
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == CODIGO_ELEGIR_CONTACTO) {
            val pendiente = resultadoContactoPendiente
            resultadoContactoPendiente = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pendiente?.success(null)
                return
            }
            try {
                val uri = data.data!!
                val proyeccion = arrayOf(
                    ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                    ContactsContract.CommonDataKinds.Phone.NUMBER
                )
                contentResolver.query(uri, proyeccion, null, null, null)?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val nombre = cursor.getString(0)?.trim() ?: ""
                        val numeroCrudo = cursor.getString(1) ?: ""
                        val numeroLimpio = numeroCrudo.replace(Regex("[^0-9+]"), "")
                        pendiente?.success(
                            mapOf("nombre" to nombre, "telefono" to numeroLimpio)
                        )
                        return
                    }
                }
                pendiente?.success(null)
            } catch (_: Throwable) {
                pendiente?.success(null)
            }
        }
    }

    private fun obtenerDisplayActivo(): Display? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        }
    }

    /**
     * Configura la tasa de refresco de la ventana para teléfonos comerciales de
     * 60 Hz y 120 Hz (incluyendo paneles adaptativos LTPO y 90 Hz) manteniendo
     * siempre la resolución física actual del dispositivo.
     */
    private fun aplicarFrecuenciaPantalla(preferirAlta: Boolean): Float {
        try {
            val activeDisplay = obtenerDisplayActivo() ?: return 60f
            val actual = activeDisplay.mode
            val mismosPixeles = activeDisplay.supportedModes.filter {
                it.physicalWidth == actual.physicalWidth &&
                    it.physicalHeight == actual.physicalHeight
            }
            if (mismosPixeles.isEmpty()) return actual.refreshRate

            val elegido = if (preferirAlta) {
                val hasta120 = mismosPixeles.filter { it.refreshRate <= TOPE_ALTA_FRECUENCIA_HZ }
                (hasta120.ifEmpty { mismosPixeles }).maxByOrNull { it.refreshRate } ?: actual
            } else {
                mismosPixeles.minByOrNull { abs(it.refreshRate - 60f) } ?: actual
            }

            val params = window.attributes
            if (params.preferredDisplayModeId != elegido.modeId ||
                params.preferredRefreshRate != elegido.refreshRate
            ) {
                params.preferredDisplayModeId = elegido.modeId
                params.preferredRefreshRate = elegido.refreshRate
                window.attributes = params
            }
            return elegido.refreshRate
        } catch (_: Throwable) {
            return 60f
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == CODIGO_PERMISO_LLAMADA) {
            // El botón rojo del widget cambia de "abrir marcador" a "llamar".
            refrescarWidgetSos()
        }
    }

    private fun refrescarWidgetSos() {
        val manager = AppWidgetManager.getInstance(this)
        val ids = manager.getAppWidgetIds(ComponentName(this, SosWidgetProvider::class.java))
        if (ids.isEmpty()) return
        val intent = Intent(this, SosWidgetProvider::class.java).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        sendBroadcast(intent)
    }
}
