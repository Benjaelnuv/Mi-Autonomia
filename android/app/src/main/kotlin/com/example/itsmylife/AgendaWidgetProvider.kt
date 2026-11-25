package com.example.itsmylife

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import android.widget.Toast
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray

class AgendaWidgetProvider : HomeWidgetProvider() {

    companion object {
        const val ACTION_TOGGLE_TASK = "com.example.itsmylife.ACTION_TOGGLE_TASK"
        const val ACTION_ADD_WATER = "com.example.itsmylife.ACTION_ADD_WATER"
        const val EXTRA_TASK_INDEX = "task_index"
        private const val MAX_VASOS_DIARIOS = 12
        private const val COOLDOWN_AGUA_MS = 10_000L
        private const val KEY_ULTIMO_VASO_MS = "widget_last_water_ms"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_TOGGLE_TASK) {
            val index = intent.getIntExtra(EXTRA_TASK_INDEX, -1)
            if (index >= 0) {
                completarTareaNativa(context, index)
            }
            return
        }
        if (intent.action == ACTION_ADD_WATER) {
            sumarVasoAguaNativo(context)
            return
        }
        super.onReceive(context, intent)
    }

    private fun sumarVasoAguaNativo(context: Context) {
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val actuales = prefs.getInt("widget_water_glasses", 0)
        if (actuales >= MAX_VASOS_DIARIOS) {
            Toast.makeText(
                context,
                "Precaución: ya llegaste al límite diario de agua ($MAX_VASOS_DIARIOS vasos).",
                Toast.LENGTH_SHORT
            ).show()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, AgendaWidgetProvider::class.java))
            onUpdate(context, manager, ids, prefs)
            return
        }

        // Antispam: evita sumar múltiples vasos por toques repetidos en pocos segundos.
        val ahora = System.currentTimeMillis()
        val ultimo = prefs.getLong(KEY_ULTIMO_VASO_MS, 0L)
        if (ahora - ultimo < COOLDOWN_AGUA_MS) {
            return
        }

        val pendientesSync = prefs.getInt("widget_water_added", 0)
        prefs.edit()
            .putInt("widget_water_glasses", actuales + 1)
            .putInt("widget_water_added", pendientesSync + 1)
            .putLong(KEY_ULTIMO_VASO_MS, ahora)
            .commit()

        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, AgendaWidgetProvider::class.java))
        onUpdate(context, manager, ids, prefs)
    }

    private fun completarTareaNativa(context: Context, index: Int) {
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val titlesJson = prefs.getString("widget_pending_titles", "[]") ?: "[]"
        val displaysJson = prefs.getString("widget_pending_displays", "[]") ?: "[]"
        val completedJson = prefs.getString("widget_completed_titles", "[]") ?: "[]"

        val titlesArr = JSONArray(titlesJson)
        val displaysArr = JSONArray(displaysJson)
        val completedArr = JSONArray(completedJson)

        if (index < titlesArr.length()) {
            completedArr.put(titlesArr.getString(index))

            val newTitles = JSONArray()
            val newDisplays = JSONArray()
            for (i in 0 until titlesArr.length()) {
                if (i != index) {
                    newTitles.put(titlesArr.getString(i))
                    if (i < displaysArr.length()) {
                        newDisplays.put(displaysArr.getString(i))
                    }
                }
            }

            prefs.edit()
                .putString("widget_completed_titles", completedArr.toString())
                .putString("widget_pending_titles", newTitles.toString())
                .putString("widget_pending_displays", newDisplays.toString())
                .putInt("widget_pending_count", newTitles.length())
                .putString("widget_task_0", if (newDisplays.length() > 0) newDisplays.getString(0) else "")
                .putString("widget_task_1", if (newDisplays.length() > 1) newDisplays.getString(1) else "")
                .putString("widget_task_2", if (newDisplays.length() > 2) newDisplays.getString(2) else "")
                .commit()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, AgendaWidgetProvider::class.java))
            onUpdate(context, manager, ids, prefs)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val pendingCount = widgetData.getInt("widget_pending_count", 0)
        val evento = widgetData.getString("widget_evento", "📅 Sin eventos")
        val vasos = widgetData.getInt("widget_water_glasses", 0)
        val metaVasos = widgetData.getInt("widget_water_goal", 8)
        val billetera = widgetData.getString("widget_wallet_summary", "💰 \$0") ?: "💰 \$0"
        val textoAgua = when {
            vasos >= MAX_VASOS_DIARIOS -> "💧 $vasos/$MAX_VASOS_DIARIOS (Máx)"
            metaVasos > 0 -> "💧 $vasos/$metaVasos (+1)"
            else -> "💧 $vasos (+1)"
        }

        val texts = listOf(
            widgetData.getString("widget_task_0", "") ?: "",
            widgetData.getString("widget_task_1", "") ?: "",
            widgetData.getString("widget_task_2", "") ?: ""
        )

        val rowIds = listOf(R.id.task_row_0, R.id.task_row_1, R.id.task_row_2)
        val checkIds = listOf(R.id.task_check_0, R.id.task_check_1, R.id.task_check_2)
        val textIds = listOf(R.id.task_text_0, R.id.task_text_1, R.id.task_text_2)
        val dividerIds = listOf(R.id.divider_0, R.id.divider_1)

        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.agenda_widget)

            views.setTextViewText(R.id.widget_count, pendingCount.toString())
            views.setTextViewText(R.id.widget_evento, evento)
            views.setTextViewText(R.id.widget_water_btn, textoAgua)
            views.setTextViewText(R.id.widget_wallet, billetera)

            // Botón interactivo +1 vaso de agua sin abrir la app
            val waterIntent = Intent(context, AgendaWidgetProvider::class.java).apply {
                action = ACTION_ADD_WATER
            }
            val pendingWater = PendingIntent.getBroadcast(
                context,
                200,
                waterIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_water_btn, pendingWater)

            // Tocar el encabezado superior abre la aplicación completa
            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (launchIntent != null) {
                val openAppIntent = PendingIntent.getActivity(
                    context,
                    0,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_header, openAppIntent)
            }

            // Mensaje de celebración al completar todas las tareas
            if (pendingCount == 0 || texts[0].isEmpty()) {
                views.setViewVisibility(R.id.widget_empty_message, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_empty_message, View.GONE)
            }

            // Asignar clic directo a cada fila y su círculo
            for (i in 0..2) {
                if (texts[i].isNotEmpty()) {
                    views.setViewVisibility(rowIds[i], View.VISIBLE)
                    views.setTextViewText(textIds[i], texts[i])

                    val toggleIntent = Intent(context, AgendaWidgetProvider::class.java).apply {
                        action = ACTION_TOGGLE_TASK
                        putExtra(EXTRA_TASK_INDEX, i)
                    }
                    val pendingToggle = PendingIntent.getBroadcast(
                        context,
                        100 + i,
                        toggleIntent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    views.setOnClickPendingIntent(rowIds[i], pendingToggle)
                    views.setOnClickPendingIntent(checkIds[i], pendingToggle)
                } else {
                    views.setViewVisibility(rowIds[i], View.GONE)
                }
            }

            views.setViewVisibility(dividerIds[0], if (texts[1].isNotEmpty()) View.VISIBLE else View.GONE)
            views.setViewVisibility(dividerIds[1], if (texts[2].isNotEmpty()) View.VISIBLE else View.GONE)

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}