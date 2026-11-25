package com.example.itsmylife

import android.Manifest
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.net.Uri
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Widget SOS 2×2 del escritorio.
 *
 * - Botón ROJO: llama con un toque a la persona de confianza guardada en
 *   "Mi perfil" (dato `sos_phone`). Si Android no dio el permiso de llamada,
 *   abre el marcador con el número ya escrito. Sin número guardado abre el
 *   marcador con el 133 (sin llamar solo, para evitar llamadas accidentales).
 * - Botón AZUL: abre la app en la pantalla de auxilio
 *   ("Necesito ayuda, por favor / ¿Me puede orientar?") SIN pedir el PIN.
 */
class SosWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val telefono = (widgetData.getString("sos_phone", "") ?: "").trim()
        val puedeLlamar = ContextCompat.checkSelfPermission(
            context, Manifest.permission.CALL_PHONE
        ) == PackageManager.PERMISSION_GRANTED

        val llamadaIntent = if (telefono.isNotEmpty() && puedeLlamar) {
            Intent(Intent.ACTION_CALL, Uri.parse("tel:$telefono"))
        } else {
            Intent(Intent.ACTION_DIAL, Uri.parse("tel:${telefono.ifEmpty { "133" }}"))
        }.apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }

        val pendingLlamada = PendingIntent.getActivity(
            context,
            300,
            llamadaIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        // itsmylife://sos → main.dart abre PantallaAuxilioSos sin PIN.
        val pendingAuxilio = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("itsmylife://sos")
        )

        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.sos_widget)
            views.setTextViewText(
                R.id.sos_call_label,
                if (telefono.isNotEmpty()) "Pedir ayuda" else "Al 133"
            )
            views.setOnClickPendingIntent(R.id.sos_call_button, pendingLlamada)
            views.setOnClickPendingIntent(R.id.sos_help_button, pendingAuxilio)
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
