package com.example.itsmylife

import android.Manifest
import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ClipData
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.ContactsContract
import android.provider.Settings
import android.view.Display
import android.widget.RemoteViews
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.abs

// local_auth exige FragmentActivity; con FlutterActivity la biometría
// siempre fallaba con "no_fragment_activity" (BUG-10). NO cambiar la herencia.
class MainActivity : FlutterFragmentActivity() {

    companion object {
        private const val CANAL_SOS = "itsmylife/sos"
        private const val CANAL_ACCESOS = "itsmylife/accesos"
        private const val CANAL_DISPLAY = "itsmylife/display"
        private const val CANAL_CONTACTOS = "itsmylife/contactos"
        private const val CANAL_ACTUALIZACION = "itsmylife/actualizacion"
        private const val CANAL_ACTUALIZACION_PROGRESO = "itsmylife/actualizacion_progreso"
        private const val CANAL_SONIDOS = "itsmylife/sonidos"
        private const val CANAL_VOZ = "itsmylife/voz"
        private const val CODIGO_PERMISO_LLAMADA = 4201
        private const val CODIGO_ELEGIR_CONTACTO = 4202
        private const val TOPE_ALTA_FRECUENCIA_HZ = 120.5f
        private val SONIDOS_PERMITIDOS = setOf(
            "sonido_remedios",
            "sonido_comida_agua",
            "sonido_trabajo_taller",
            "sonido_descanso",
            "sonido_tarea",
            "alarma_suave",
        )
    }

    private var preferirAltaFrecuencia: Boolean = true
    private var resultadoContactoPendiente: MethodChannel.Result? = null
    private var previewPlayer: MediaPlayer? = null
    private var vozPlayer: MediaPlayer? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var progresoSink: EventChannel.EventSink? = null
    private val cancelarDescargaActual = AtomicBoolean(false)
    private val descargandoAhora = AtomicBoolean(false)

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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_ACCESOS)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "fijarAccesoPictogramas" -> {
                        result.success(solicitarFijarAccesoPictogramas())
                    }
                    "fijarWidgetPictogramas" -> {
                        result.success(solicitarFijarWidgetPictogramas())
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

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_ACTUALIZACION_PROGRESO)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    progresoSink = events
                }

                override fun onCancel(arguments: Any?) {
                    progresoSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_SONIDOS)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "reproducirPreview" -> {
                        val recurso = call.argument<String>("recurso") ?: ""
                        result.success(reproducirSonidoPreview(recurso))
                    }
                    "detenerPreview" -> {
                        detenerSonidoPreview()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_VOZ)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "reproducirAsset" -> {
                        val asset = call.argument<String>("asset") ?: ""
                        val velocidad =
                            call.argument<Number>("velocidad")?.toDouble() ?: 1.0
                        result.success(
                            reproducirVozPregrabada(flutterEngine, asset, velocidad)
                        )
                    }
                    "detener" -> {
                        detenerVozPregrabada()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_ACTUALIZACION)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "obtenerVersionInstalada" -> {
                        val version = try {
                            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                packageManager.getPackageInfo(
                                    packageName,
                                    PackageManager.PackageInfoFlags.of(0)
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                packageManager.getPackageInfo(packageName, 0)
                            }
                            info.versionName
                        } catch (_: Throwable) {
                            null
                        }
                        result.success(version)
                    }
                    "puedeInstalarPaquetes" -> {
                        val puede = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(puede)
                    }
                    "abrirPermisoInstalar" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(intent)
                            }
                            result.success(true)
                        } catch (_: Throwable) {
                            result.success(false)
                        }
                    }
                    "descargarApk" -> {
                        val url = call.argument<String>("url") ?: ""
                        val tamanoEsperado = (call.argument<Number>("tamanoEsperado"))?.toLong() ?: -1L
                        if (!esUrlGitHubPermitida(url)) {
                            result.success(false)
                            emitirProgreso(
                                mapOf(
                                    "estado" to "error",
                                    "error" to "Dirección de descarga no permitida."
                                )
                            )
                            return@setMethodCallHandler
                        }
                        if (!descargandoAhora.compareAndSet(false, true)) {
                            result.success(true)
                            return@setMethodCallHandler
                        }
                        cancelarDescargaActual.set(false)
                        result.success(true)
                        Thread {
                            descargarApkEnSegundoPlano(url, tamanoEsperado)
                        }.start()
                    }
                    "cancelarDescarga" -> {
                        cancelarDescargaActual.set(true)
                        result.success(true)
                    }
                    "instalarApk" -> {
                        val ruta = call.argument<String>("ruta") ?: ""
                        result.success(lanzarInstaladorNativo(ruta))
                    }
                    "limpiarCacheApk" -> {
                        if (!descargandoAhora.get()) {
                            try {
                                val dir = File(cacheDir, "actualizaciones")
                                if (dir.exists()) {
                                    dir.listFiles()?.forEach { it.delete() }
                                }
                            } catch (_: Throwable) {
                            }
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun esUrlGitHubPermitida(url: String): Boolean {
        return url.startsWith("https://github.com/") ||
            url.startsWith("https://objects.githubusercontent.com/") ||
            url.startsWith("https://release-assets.githubusercontent.com/")
    }

    private fun emitirProgreso(evento: Map<String, Any?>) {
        mainHandler.post {
            try {
                progresoSink?.success(evento)
            } catch (_: Throwable) {
            }
        }
    }

    private fun descargarApkEnSegundoPlano(urlInicial: String, tamanoEsperado: Long) {
        val dir = File(cacheDir, "actualizaciones").apply { mkdirs() }
        val archivoFinal = File(dir, "mi_autonomia_update.apk")
        val archivoParcial = File(dir, "mi_autonomia_update.apk.part")
        var conexion: HttpURLConnection? = null
        try {
            emitirProgreso(
                mapOf(
                    "estado" to "descargando",
                    "porcentaje" to 0.0,
                    "descargados" to 0L,
                    "total" to if (tamanoEsperado > 0) tamanoEsperado else -1L
                )
            )

            var urlActual = urlInicial
            var redirecciones = 0
            while (redirecciones < 6) {
                val conn = (URL(urlActual).openConnection() as HttpURLConnection).apply {
                    instanceFollowRedirects = false
                    connectTimeout = 15000
                    readTimeout = 20000
                    setRequestProperty("User-Agent", "Mi-Autonomia-App")
                    setRequestProperty("Accept", "application/octet-stream")
                }
                val codigo = conn.responseCode
                if (codigo == HttpURLConnection.HTTP_MOVED_PERM ||
                    codigo == HttpURLConnection.HTTP_MOVED_TEMP ||
                    codigo == HttpURLConnection.HTTP_SEE_OTHER ||
                    codigo == 307 ||
                    codigo == 308
                ) {
                    val destino = conn.getHeaderField("Location")
                    conn.disconnect()
                    if (destino.isNullOrBlank() || !destino.startsWith("https://")) {
                        throw IllegalStateException("Redirección inválida.")
                    }
                    urlActual = destino
                    redirecciones++
                    continue
                }
                conexion = conn
                break
            }

            val conn = conexion ?: throw IllegalStateException("Demasiadas redirecciones.")
            if (conn.responseCode !in 200..299) {
                throw IllegalStateException("Error del servidor (${conn.responseCode}).")
            }

            val totalHeader = conn.contentLengthLong
            val total = when {
                totalHeader > 0 -> totalHeader
                tamanoEsperado > 0 -> tamanoEsperado
                else -> -1L
            }

            if (archivoParcial.exists()) archivoParcial.delete()

            var descargados = 0L
            var ultimoEmitidoMs = 0L
            var ultimoPorcentaje = -1
            val buffer = ByteArray(16 * 1024)

            conn.inputStream.use { entrada ->
                FileOutputStream(archivoParcial).use { salida ->
                    while (true) {
                        if (cancelarDescargaActual.get()) {
                            archivoParcial.delete()
                            emitirProgreso(mapOf("estado" to "cancelado"))
                            return
                        }
                        val leidos = entrada.read(buffer)
                        if (leidos == -1) break
                        salida.write(buffer, 0, leidos)
                        descargados += leidos

                        val ahora = System.currentTimeMillis()
                        val pctInt = if (total > 0) {
                            ((descargados * 100L) / total).toInt().coerceIn(0, 100)
                        } else {
                            -1
                        }
                        if (ahora - ultimoEmitidoMs >= 90L || pctInt > ultimoPorcentaje) {
                            ultimoEmitidoMs = ahora
                            ultimoPorcentaje = pctInt
                            val progreso = if (total > 0) {
                                (descargados.toDouble() / total.toDouble()).coerceIn(0.0, 1.0)
                            } else {
                                -1.0
                            }
                            emitirProgreso(
                                mapOf(
                                    "estado" to "descargando",
                                    "porcentaje" to progreso,
                                    "descargados" to descargados,
                                    "total" to total
                                )
                            )
                        }
                    }
                    salida.flush()
                }
            }

            // Verifica que sea un archivo APK/ZIP válido (cabecera PK y tamaño razonable).
            val bytesCabecera = ByteArray(2)
            val cabeceraOk = archivoParcial.length() > 1024 * 1024 &&
                archivoParcial.inputStream().use { it.read(bytesCabecera) == 2 } &&
                bytesCabecera[0] == 0x50.toByte() &&
                bytesCabecera[1] == 0x4B.toByte()

            if (!cabeceraOk) {
                archivoParcial.delete()
                throw IllegalStateException("El archivo descargado no es un instalador válido.")
            }

            if (archivoFinal.exists()) archivoFinal.delete()
            if (!archivoParcial.renameTo(archivoFinal)) {
                archivoParcial.copyTo(archivoFinal, overwrite = true)
                archivoParcial.delete()
            }

            emitirProgreso(
                mapOf(
                    "estado" to "descargado",
                    "porcentaje" to 1.0,
                    "descargados" to descargados,
                    "total" to if (total > 0) total else descargados,
                    "ruta" to archivoFinal.absolutePath
                )
            )
        } catch (t: Throwable) {
            try {
                archivoParcial.delete()
            } catch (_: Throwable) {
            }
            if (!cancelarDescargaActual.get()) {
                emitirProgreso(
                    mapOf(
                        "estado" to "error",
                        "error" to (t.message ?: "Error al descargar la actualización.")
                    )
                )
            }
        } finally {
            try {
                conexion?.disconnect()
            } catch (_: Throwable) {
            }
            descargandoAhora.set(false)
        }
    }

    private fun lanzarInstaladorNativo(ruta: String): Boolean {
        return try {
            val archivo = File(ruta)
            if (!archivo.exists()) return false
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.actualizacion.fileprovider",
                archivo
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                clipData = ClipData.newRawUri("apk", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            startActivity(intent)
            true
        } catch (_: Throwable) {
            false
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

    private fun solicitarFijarAccesoPictogramas(): Boolean {
        return try {
            if (!ShortcutManagerCompat.isRequestPinShortcutSupported(this)) {
                return false
            }
            val lanzamiento = Intent(this, MainActivity::class.java).apply {
                action = "es.antonborri.home_widget.action.LAUNCH"
                data = Uri.parse("itsmylife://pictogramas")
            }
            val acceso = ShortcutInfoCompat.Builder(this, "acceso_fijo_pictogramas")
                .setShortLabel(getString(R.string.acceso_pictogramas_corto))
                .setLongLabel(getString(R.string.acceso_pictogramas_largo))
                .setIcon(IconCompat.createWithResource(this, R.mipmap.ic_launcher))
                .setIntent(lanzamiento)
                .build()
            ShortcutManagerCompat.requestPinShortcut(this, acceso, null)
        } catch (_: Throwable) {
            false
        }
    }

    private fun solicitarFijarWidgetPictogramas(): Boolean {
        return try {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
            val manager = AppWidgetManager.getInstance(this)
            if (!manager.isRequestPinAppWidgetSupported) return false
            val provider = ComponentName(this, PictogramasWidgetProvider::class.java)
            val preview = RemoteViews(packageName, R.layout.pictogramas_widget)
            val extras = Bundle().apply {
                putParcelable(AppWidgetManager.EXTRA_APPWIDGET_PREVIEW, preview)
            }
            manager.requestPinAppWidget(provider, extras, null)
        } catch (_: Throwable) {
            false
        }
    }

    override fun onDestroy() {
        detenerSonidoPreview()
        detenerVozPregrabada()
        super.onDestroy()
    }

    private fun reproducirSonidoPreview(recurso: String): Boolean {
        if (!SONIDOS_PERMITIDOS.contains(recurso)) return false
        return try {
            detenerSonidoPreview()
            val resId = resources.getIdentifier(recurso, "raw", packageName)
            if (resId == 0) return false
            val afd = resources.openRawResourceFd(resId) ?: return false
            val player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                afd.close()
                setOnCompletionListener {
                    try {
                        it.release()
                    } catch (_: Throwable) {
                    }
                    if (previewPlayer === it) {
                        previewPlayer = null
                    }
                }
                prepare()
                start()
            }
            previewPlayer = player
            true
        } catch (_: Throwable) {
            detenerSonidoPreview()
            false
        }
    }

    private fun detenerSonidoPreview() {
        val player = previewPlayer ?: return
        previewPlayer = null
        try {
            if (player.isPlaying) {
                player.stop()
            }
        } catch (_: Throwable) {
        }
        try {
            player.release()
        } catch (_: Throwable) {
        }
    }

    private fun reproducirVozPregrabada(
        flutterEngine: FlutterEngine,
        asset: String,
        velocidad: Double
    ): Boolean {
        if (!asset.startsWith("assets/voces/") ||
            !asset.endsWith(".mp3") ||
            asset.contains("..")
        ) {
            return false
        }
        return try {
            detenerVozPregrabada()
            val lookupKey = flutterEngine.flutterLoader.getLookupKeyForAsset(asset)
            val afd = assets.openFd(lookupKey)
            val player = MediaPlayer()
            try {
                player.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
                player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            } finally {
                try {
                    afd.close()
                } catch (_: Throwable) {
                }
            }
            player.setOnCompletionListener { liberarVozPlayer(it) }
            player.setOnErrorListener { mp, _, _ ->
                liberarVozPlayer(mp)
                true
            }
            player.prepare()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                try {
                    val speed = velocidad.toFloat().coerceIn(0.5f, 1.5f)
                    player.playbackParams = player.playbackParams.setSpeed(speed)
                } catch (_: Throwable) {
                }
            }
            player.start()
            vozPlayer = player
            true
        } catch (_: Throwable) {
            detenerVozPregrabada()
            false
        }
    }

    private fun liberarVozPlayer(player: MediaPlayer) {
        try {
            player.release()
        } catch (_: Throwable) {
        }
        if (vozPlayer === player) {
            vozPlayer = null
        }
    }

    private fun detenerVozPregrabada() {
        val player = vozPlayer ?: return
        vozPlayer = null
        try {
            if (player.isPlaying) {
                player.stop()
            }
        } catch (_: Throwable) {
        }
        try {
            player.release()
        } catch (_: Throwable) {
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
